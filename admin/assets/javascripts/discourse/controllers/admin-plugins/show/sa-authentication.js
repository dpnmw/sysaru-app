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

  get nativeLoginEnabled() {
    return this._nativeLogin ?? this.model?.native_login ?? false;
  }

  @action
  async toggleNativeLogin() {
    const newValue = !this.nativeLoginEnabled;
    try {
      await ajax("/admin/plugins/sysaru-app/auth/settings.json", {
        type: "PUT",
        data: { native_login: newValue },
      });
      this._nativeLogin = newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }
}
