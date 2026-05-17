import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class SaBrandingController extends Controller {
  @service toasts;
  @tracked configs = null;
  @tracked saving = false;
  @tracked isLocked = true;

  constructor() {
    super(...arguments);
    this._fetchLicense();
  }

  async _fetchLicense() {
    try {
      const result = await ajax("/admin/plugins/sysaru-app/license/status.json");
      this.isLocked = !result.licensed;
    } catch {
      this.isLocked = true;
    }
  }

  get computedConfigs() {
    return this.configs ?? this.model?.configs ?? [];
  }

  @action
  updateValue(config, event) {
    config.config_value = event.target.value;
    this.configs = [...this.computedConfigs];
  }

  @action
  toggleConfigValue(config) {
    config.config_value = config.config_value === "true" ? "false" : "true";
    this.configs = [...this.computedConfigs];
  }

  @action
  discard() {
    this.configs = null;
  }

  @action
  async save() {
    this.saving = true;
    try {
      const allConfigs = this.computedConfigs;
      await ajax(`/admin/plugins/sysaru-app/configs/bulk.json`, {
        type: "PUT",
        data: {
          configs: allConfigs.map((c) => ({
            id: c.id,
            config_value: c.config_value,
          })),
        },
      });
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.branding.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.saving = false;
    }
  }
}
