import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class SaFeaturesController extends Controller {
  @service toasts;

  @tracked flags = null;
  @tracked _watchListSync = null;
  @tracked _videoThumbnails = null;
  @tracked _videoMinRole = null;
  @tracked _videoMaxSizeMb = null;
  @tracked _videoAllowedExtensions = null;

  get computedFlags() {
    return this.flags ?? this.model?.flags ?? [];
  }

  get watchListSyncEnabled() {
    return this._watchListSync ?? this.model?.watch_list_sync_enabled ?? false;
  }

  get videoThumbnailsEnabled() {
    return (
      this._videoThumbnails ?? this.model?.video_thumbnails_enabled ?? true
    );
  }

  get videoMinRole() {
    return this._videoMinRole ?? this.model?.video_min_role ?? "staff";
  }

  get videoMaxSizeMb() {
    return this._videoMaxSizeMb ?? this.model?.video_max_size_mb ?? 64;
  }

  get videoAllowedExtensions() {
    return (
      this._videoAllowedExtensions ??
      this.model?.video_allowed_extensions ??
      "mp4"
    );
  }

  get videoMinRoleOptions() {
    return ["staff", "tl4", "tl3", "tl2", "tl1", "tl0"].map((value) => ({
      value,
      label: i18n(`sysaru_app.admin.features.video_roles.${value}`),
    }));
  }

  resetState() {
    this.flags = null;
    this._watchListSync = null;
    this._videoThumbnails = null;
    this._videoMinRole = null;
    this._videoMaxSizeMb = null;
    this._videoAllowedExtensions = null;
  }

  async #put(data) {
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data,
      });
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
      return true;
    } catch (e) {
      popupAjaxError(e);
      return false;
    }
  }

  @action
  async toggleFlag(flag, event) {
    const newValue = flag.config_value === "true" ? "false" : "true";
    const saved = await this.#put({
      flags: [{ config_key: flag.config_key, config_value: newValue }],
    });
    if (saved) {
      this.flags = this.computedFlags.map((f) =>
        f.id === flag.id ? { ...f, config_value: newValue } : f
      );
    } else if (event?.target) {
      event.target.checked = flag.config_value === "true";
    }
  }

  @action
  async updateFlagValue(flag, event) {
    const previous = this.computedFlags;
    const newValue = event.target.value;
    this.flags = previous.map((f) =>
      f.id === flag.id ? { ...f, config_value: newValue } : f
    );
    const saved = await this.#put({
      flags: [{ config_key: flag.config_key, config_value: newValue }],
    });
    if (!saved) {
      this.flags = previous;
      event.target.value = flag.config_value ?? "";
    }
  }

  @action
  async toggleWatchListSync(event) {
    const newValue = !this.watchListSyncEnabled;
    if (await this.#put({ watch_list_sync_enabled: newValue })) {
      this._watchListSync = newValue;
    }
    event.target.checked = this.watchListSyncEnabled;
  }

  @action
  async toggleVideoThumbnails(event) {
    const newValue = !this.videoThumbnailsEnabled;
    if (await this.#put({ video_thumbnails_enabled: newValue })) {
      this._videoThumbnails = newValue;
    }
    event.target.checked = this.videoThumbnailsEnabled;
  }

  @action
  async updateVideoMinRole(event) {
    const newValue = event.target.value;
    if (await this.#put({ video_min_role: newValue })) {
      this._videoMinRole = newValue;
    }
    event.target.value = this.videoMinRole;
  }

  @action
  async updateVideoMaxSizeMb(event) {
    const newValue = parseInt(event.target.value, 10);
    if (Number.isNaN(newValue) || newValue < 1) {
      event.target.value = this.videoMaxSizeMb;
      return;
    }
    if (await this.#put({ video_max_size_mb: newValue })) {
      this._videoMaxSizeMb = newValue;
    }
    event.target.value = this.videoMaxSizeMb;
  }

  @action
  async updateVideoAllowedExtensions(event) {
    const newValue = event.target.value;
    if (await this.#put({ video_allowed_extensions: newValue })) {
      this._videoAllowedExtensions = newValue;
    }
    event.target.value = this.videoAllowedExtensions;
  }
}
