# frozen_string_literal: true

module SysaruApp
  class AdminAuthenticationController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def status
      render json: {
               native_login: SiteSetting.sysaru_app_native_login_enabled,
               # The switch above only takes effect while the forum has no
               # other way in. These say whether it does right now and what
               # is in the way, so the tab can explain a switch that is on
               # but doing nothing.
               native_login_available: SysaruApp::NativeLogin.available?,
               external_providers: SysaruApp::NativeLogin.external_providers,
               app_scheme_redirect: SysaruApp::NativeLogin.app_scheme_redirect_allowed?,
               login_code: SiteSetting.sysaru_app_login_code_enabled,
               login_code_signup: SiteSetting.sysaru_app_login_code_signup_enabled,
               # What core contributes to the two switches above. The tab shows
               # these next to the toggles, because a toggle that is on while
               # core's part is off sends no email and creates no account, and
               # nothing else would tell the admin why.
               login_code_supported: SysaruApp::LoginCode.supported?,
               login_code_core_enabled: SysaruApp::LoginCode.core_enabled?,
               login_code_available: SysaruApp::LoginCode.available?,
               login_code_signup_available: SysaruApp::LoginCode.signup_available?,
               local_logins_via_email: SiteSetting.enable_local_logins_via_email,
               allow_new_registrations: SiteSetting.allow_new_registrations,
               invite_only: SiteSetting.invite_only,
               require_invite_code: SiteSetting.require_invite_code,
               local_login: SiteSetting.enable_local_logins,
               google: SiteSetting.enable_google_oauth2_logins,
               facebook: SiteSetting.enable_facebook_logins,
               apple:
                 SiteSetting.respond_to?(:sign_in_with_apple_enabled) &&
                   SiteSetting.sign_in_with_apple_enabled,
               github: SiteSetting.enable_github_logins,
               discourse_connect: SiteSetting.enable_discourse_connect,
               enforce_second_factor: SiteSetting.enforce_second_factor,
               user_api_key_allowed_groups: SiteSetting.user_api_key_allowed_groups,
               active_mobile_keys_count:
                 UserApiKey
                   .joins(:client)
                   .where(user_api_key_clients: { client_id: NativeAuthController::CLIENT_ID })
                   .where(revoked_at: nil)
                   .count,
             }
    end

    # Re-adds the app's redirect entries to core's allowed_user_api_auth_redirects.
    # The boot hook does the same, but only at boot and only while the plugin
    # is enabled, so this is the way to fix a forum that has not restarted since
    # picking up the entry, or where an admin removed it by hand.
    def repair_redirects
      added = SysaruApp::NativeLogin.ensure_auth_redirects!
      render json: {
               added: added,
               app_scheme_redirect: SysaruApp::NativeLogin.app_scheme_redirect_allowed?,
             }
    end

    # Each switch is written only when its key is in the request, so a toggle
    # that sends one key cannot reset the others to false by omission.
    def update
      bool = ActiveModel::Type::Boolean.new

      if params.key?(:native_login)
        SiteSetting.sysaru_app_native_login_enabled = bool.cast(params[:native_login])
      end
      if params.key?(:login_code)
        SiteSetting.sysaru_app_login_code_enabled = bool.cast(params[:login_code])
      end
      if params.key?(:login_code_signup)
        SiteSetting.sysaru_app_login_code_signup_enabled = bool.cast(params[:login_code_signup])
      end

      render json: {
               native_login: SiteSetting.sysaru_app_native_login_enabled,
               login_code: SiteSetting.sysaru_app_login_code_enabled,
               login_code_signup: SiteSetting.sysaru_app_login_code_signup_enabled,
               login_code_available: SysaruApp::LoginCode.available?,
               login_code_signup_available: SysaruApp::LoginCode.signup_available?,
             }
    end
  end
end
