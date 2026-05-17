import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

// Controller backing the Mode admin tab. Two pieces of state, two actions.
//
// State
//   - defaultMode: "dynamic" | "static"
//   - clearCacheToken: opaque rotation token; we only display whether one
//     has ever been set (for support diagnostics), not the value itself.
//
// Actions
//   - setMode(value): persists the new mode. No restart prompt — apps
//     observe the change on their next 24h /state poll. We deliberately
//     don't try to push the change immediately; that would require a push
//     payload contract we don't want to design around a rare admin event.
//   - clearAllDeviceCaches(): rotates the token. Apps see the mismatch on
//     their next poll and wipe their local caches once.
export default class SaModeController extends Controller {
  @service toasts;
  @service dialog;

  @tracked _defaultMode = null;
  @tracked _clearCacheToken = null;
  @tracked _isClearing = false;

  get defaultMode() {
    return this._defaultMode ?? this.model?.default_mode ?? "dynamic";
  }

  get clearCacheToken() {
    return this._clearCacheToken ?? this.model?.clear_cache_token ?? "";
  }

  get isStatic() {
    return this.defaultMode === "static";
  }

  get isDynamic() {
    return this.defaultMode === "dynamic";
  }

  get hasClearCacheBeenIssued() {
    return this.clearCacheToken && this.clearCacheToken.length > 0;
  }

  @action
  async setDynamic() {
    await this._setMode("dynamic");
  }

  @action
  async setStatic() {
    await this._setMode("static");
  }

  async _setMode(value) {
    if (this.defaultMode === value) {
      return;
    }
    try {
      const result = await ajax("/admin/plugins/sysaru-app/mode.json", {
        type: "PUT",
        data: { default_mode: value },
      });
      this._defaultMode = result.default_mode;
      this._clearCacheToken = result.clear_cache_token;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.mode.saved") },
        duration: 2500,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  clearAllDeviceCaches() {
    this.dialog.confirm({
      message: i18n("sysaru_app.admin.mode.clear_cache_confirm"),
      didConfirm: async () => {
        this._isClearing = true;
        try {
          const result = await ajax(
            "/admin/plugins/sysaru-app/mode/clear_cache.json",
            { type: "POST" }
          );
          this._clearCacheToken = result.clear_cache_token;
          this.toasts.success({
            data: { message: i18n("sysaru_app.admin.mode.clear_cache_sent") },
            duration: 3000,
          });
        } catch (e) {
          popupAjaxError(e);
        } finally {
          this._isClearing = false;
        }
      },
    });
  }
}
