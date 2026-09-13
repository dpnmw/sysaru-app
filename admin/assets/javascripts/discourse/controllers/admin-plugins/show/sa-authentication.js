import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class SaAuthenticationController extends Controller {
  @service toasts;
  @tracked _nativeLogin = null;
  @tracked _loginCode = null;
  @tracked _loginCodeSignup = null;
  @tracked _appSchemeRedirect = null;
  @tracked repairingRedirect = false;

  // Whether sysaru://auth_redirect is in core's allowed_user_api_auth_redirects.
  // The plugin adds it on boot; this shows whether it actually is there now.
  get appSchemeRedirect() {
    return this._appSchemeRedirect ?? this.model?.app_scheme_redirect ?? false;
  }

  @action
  async repairRedirect() {
    if (this.repairingRedirect) {
      return;
    }
    this.repairingRedirect = true;
    try {
      const result = await ajax(
        "/admin/plugins/sysaru-app/auth/redirects/repair.json",
        { type: "POST" },
      );
      this._appSchemeRedirect = result.app_scheme_redirect;
      this.toasts.success({
        data: {
          message: result.app_scheme_redirect
            ? "App redirect scheme added to the allowed redirects."
            : "The redirect could not be added. Check allowed user api auth redirects in Login settings.",
        },
        duration: 3000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.repairingRedirect = false;
    }
  }

  get nativeLoginEnabled() {
    return this._nativeLogin ?? this.model?.native_login ?? false;
  }

  // The server's list of other ways in (DiscourseConnect, Google, Apple...).
  // Any entry means native login is off in the app whatever the switch says,
  // because those providers can only be completed in a browser.
  get externalProviders() {
    return this.model?.external_providers ?? [];
  }

  get nativeLoginBlocked() {
    return this.externalProviders.length > 0;
  }

  get externalProvidersLabel() {
    const names = {
      discourse_connect: "DiscourseConnect",
      google_oauth2: "Google",
      facebook: "Facebook",
      apple: "Apple",
      github: "GitHub",
      twitter: "X (Twitter)",
      discord: "Discord",
      discourse_id: "Discourse ID",
    };
    return this.externalProviders.map((n) => names[n] ?? n).join(", ");
  }

  get loginCodeEnabled() {
    return this._loginCode ?? this.model?.login_code ?? false;
  }

  get loginCodeSignupEnabled() {
    return this._loginCodeSignup ?? this.model?.login_code_signup ?? false;
  }

  // Core's side of the code switch. `supported` is whether this Discourse has
  // the feature at all; `coreEnabled` is whether its upcoming change is on for
  // everyone and local logins via email are allowed.
  get loginCodeSupported() {
    return this.model?.login_code_supported === true;
  }

  get loginCodeCoreEnabled() {
    return this.model?.login_code_core_enabled === true;
  }

  // The code toggle only means something while native login is on, since the
  // code tab lives on the native login screen.
  get loginCodeLocked() {
    return !this.nativeLoginEnabled || !this.loginCodeSupported;
  }

  get loginCodeSignupLocked() {
    return this.loginCodeLocked || !this.loginCodeEnabled;
  }

  get registrationsOpen() {
    return (
      this.model?.allow_new_registrations === true &&
      this.model?.invite_only !== true &&
      this.model?.require_invite_code !== true
    );
  }

  // Which core setting is standing in the way of code signup, for the notice.
  get registrationsBlocker() {
    if (!this.model) {
      return null;
    }
    if (this.model.allow_new_registrations !== true) {
      return "allow new registrations";
    }
    if (this.model.invite_only === true) {
      return "invite only";
    }
    if (this.model.require_invite_code === true) {
      return "require invite code";
    }
    return null;
  }

  async #save(data) {
    try {
      const result = await ajax(
        "/admin/plugins/sysaru-app/auth/settings.json",
        { type: "PUT", data },
      );
      this._nativeLogin = result.native_login;
      this._loginCode = result.login_code;
      this._loginCodeSignup = result.login_code_signup;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  toggleNativeLogin() {
    return this.#save({ native_login: !this.nativeLoginEnabled });
  }

  @action
  toggleLoginCode() {
    if (this.loginCodeLocked) {
      return;
    }
    return this.#save({ login_code: !this.loginCodeEnabled });
  }

  @action
  toggleLoginCodeSignup() {
    if (this.loginCodeSignupLocked) {
      return;
    }
    return this.#save({ login_code_signup: !this.loginCodeSignupEnabled });
  }
}
