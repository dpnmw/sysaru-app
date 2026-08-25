import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { i18n } from "discourse-i18n";

// "north-america" → "North America". Labels are derived from the slugs the
// server sends, so growing a vocabulary is a server-side change only.
function segmentLabel(slug) {
  return String(slug)
    .split("-")
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(" ");
}

export default class SaConnectController extends Controller {
  @service toasts;

  @tracked _listed = null;
  @tracked isWorking = false;
  @tracked _category = null;
  @tracked _location = null;

  get listed() {
    return this._listed ?? this.model?.listed ?? false;
  }

  get category() {
    return this._category ?? this.model?.category ?? "general";
  }

  get location() {
    return this._location ?? this.model?.location ?? "global";
  }

  get categoryChoices() {
    return (this.model?.categories ?? ["general"]).map((slug) => ({
      id: slug,
      name: segmentLabel(slug),
    }));
  }

  get locationChoices() {
    return (this.model?.locations ?? ["global"]).map((slug) => ({
      id: slug,
      name: segmentLabel(slug),
    }));
  }

  @action
  async list() {
    await this._opt("add");
  }

  @action
  async remove() {
    await this._opt("remove");
  }

  @action
  async setCategory(event) {
    this._category = event.target.value;
    await this._saveSegments();
  }

  @action
  async setLocation(event) {
    this._location = event.target.value;
    await this._saveSegments();
  }

  // Persist the placement. Not listed → plain save (remembered for the
  // eventual listing). Listed → re-list, which persists AND refreshes the
  // directory entry so the app sees the new segments.
  async _saveSegments() {
    if (this.listed) {
      await this._opt("add", { silent: true });
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.connect.placement_saved") },
        duration: 2500,
      });
      return;
    }
    try {
      await ajax("/admin/plugins/sysaru-app/directory/opt.json", {
        type: "POST",
        data: {
          action_type: "save",
          category: this.category,
          location: this.location,
        },
      });
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.connect.placement_saved") },
        duration: 2500,
      });
    } catch {
      this.toasts.error({
        data: { message: i18n("sysaru_app.admin.connect.error.generic") },
        duration: 4000,
      });
    }
  }

  async _opt(actionType, { silent = false } = {}) {
    if (this.isWorking) {
      return;
    }
    this.isWorking = true;
    try {
      const res = await ajax("/admin/plugins/sysaru-app/directory/opt.json", {
        type: "POST",
        data: {
          action_type: actionType,
          category: this.category,
          location: this.location,
        },
      });
      this._listed = res.listed;
      if (!silent) {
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
      }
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
