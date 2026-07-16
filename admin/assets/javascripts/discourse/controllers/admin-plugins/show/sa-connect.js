import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { i18n } from "discourse-i18n";

export default class SaConnectController extends Controller {
  @service toasts;

  @tracked _listed = null;
  @tracked isWorking = false;

  get listed() {
    return this._listed ?? this.model?.listed ?? false;
  }

  @action
  async list() {
    await this._opt("add");
  }

  @action
  async remove() {
    await this._opt("remove");
  }

  async _opt(actionType) {
    if (this.isWorking) {
      return;
    }
    this.isWorking = true;
    try {
      const res = await ajax("/admin/plugins/sysaru-app/directory/opt.json", {
        type: "POST",
        data: { action_type: actionType },
      });
      this._listed = res.listed;
      this.toasts.success({
        data: {
          message: i18n(
            actionType === "add"
              ? "sysaru_app.admin.connect.listed_toast"
              : "sysaru_app.admin.connect.removed_toast"
          ),
        },
        duration: 2500,
      });
    } catch (e) {
      const err = e?.jqXHR?.responseJSON?.error;
      this.toasts.error({
        data: {
          message: i18n(`sysaru_app.admin.connect.error.${err ?? "generic"}`, {
            defaultValue: i18n("sysaru_app.admin.connect.error.generic"),
          }),
        },
        duration: 4000,
      });
    } finally {
      this.isWorking = false;
    }
  }
}
