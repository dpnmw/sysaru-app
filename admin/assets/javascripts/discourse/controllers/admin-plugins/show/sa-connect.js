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

  @tracked isWorking = false;
  @tracked _listed = null;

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
    const previous = this._category;
    this._category = event.target.value;
    if (!(await this._saveSegments())) {
      this._category = previous;
      event.target.value = this.category;
    }
  }

  @action
  async setLocation(event) {
    const previous = this._location;
    this._location = event.target.value;
    if (!(await this._saveSegments())) {
      this._location = previous;
      event.target.value = this.location;
    }
  }

  resetState() {
    this._listed = null;
    this._category = null;
    this._location = null;
  }

  // Store the placement. A listed forum re-lists, which stores and refreshes.
  async _saveSegments() {
    if (this.listed) {
      const saved = await this._opt("add", { silent: true });
      if (saved) {
        this.toasts.success({
          data: { message: i18n("sysaru_app.admin.connect.placement_saved") },
          duration: 2500,
        });
      }
      return saved;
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
      return true;
    } catch {
      this.toasts.error({
        data: { message: i18n("sysaru_app.admin.connect.error.generic") },
        duration: 4000,
      });
      return false;
    }
  }

  async _opt(actionType, { silent = false } = {}) {
    if (this.isWorking) {
      return false;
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
      return true;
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
      return false;
    } finally {
      this.isWorking = false;
    }
  }
}
