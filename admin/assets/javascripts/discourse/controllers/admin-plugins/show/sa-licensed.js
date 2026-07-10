import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

const BASE = "/admin/plugins/sysaru-app/license";

export default class SaLicensedController extends Controller {
  @service toasts;
  @tracked _status = null;
  @tracked keyInput = "";
  @tracked loading = false;

  get status() {
    return this._status ?? this.model ?? null;
  }

  @action
  updateKey(event) {
    this.keyInput = event.target.value;
  }

  @action
  async activate() {
    const key = this.keyInput.trim();
    if (!key) {
      return;
    }
    this.loading = true;
    try {
      this._status = await ajax(`${BASE}/activate.json`, {
        type: "POST",
        data: { license_key: key },
      });
      this.keyInput = "";
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.licensed.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.loading = false;
    }
  }

  @action
  async recheck() {
    this.loading = true;
    try {
      this._status = await ajax(`${BASE}/check.json`, { type: "POST" });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.loading = false;
    }
  }

  @action
  async reset() {
    this.loading = true;
    try {
      this._status = await ajax(`${BASE}/reset.json`, { type: "POST" });
      this.keyInput = "";
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.loading = false;
    }
  }
}
