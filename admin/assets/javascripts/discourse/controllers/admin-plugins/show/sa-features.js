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
    return [
      { value: "staff", label: "Staff (admins + moderators)" },
      { value: "tl4", label: "Trust Level 4 — Leader" },
      { value: "tl3", label: "Trust Level 3 — Regular" },
      { value: "tl2", label: "Trust Level 2 — Member" },
      { value: "tl1", label: "Trust Level 1 — Basic" },
      { value: "tl0", label: "Trust Level 0 — New User" },
    ];
  }

  @action
  async toggleFlag(flag) {
    const current = flag.config_value;
    const newValue = current === "true" ? "false" : "true";
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: {
          flags: [{ config_key: flag.config_key, config_value: newValue }],
        },
      });
      const updated = this.computedFlags.map((f) =>
        f.id === flag.id ? { ...f, config_value: newValue } : f
      );
      this.flags = updated;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async updateFlagValue(flag, event) {
    const newValue = event.target.value;
    const updated = this.computedFlags.map((f) =>
      f.id === flag.id ? { ...f, config_value: newValue } : f
    );
    this.flags = updated;
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: {
          flags: [{ config_key: flag.config_key, config_value: newValue }],
        },
      });
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async toggleWatchListSync() {
    const newValue = !this.watchListSyncEnabled;
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: { watch_list_sync_enabled: newValue },
      });
      this._watchListSync = newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async toggleVideoThumbnails() {
    const newValue = !this.videoThumbnailsEnabled;
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: { video_thumbnails_enabled: newValue },
      });
      this._videoThumbnails = newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async updateVideoMinRole(event) {
    const newValue = event.target.value;
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: { video_min_role: newValue },
      });
      this._videoMinRole = newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async updateVideoMaxSizeMb(event) {
    const newValue = parseInt(event.target.value, 10);
    if (Number.isNaN(newValue) || newValue < 1) {
      return;
    }
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: { video_max_size_mb: newValue },
      });
      this._videoMaxSizeMb = newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async updateVideoAllowedExtensions(event) {
    const newValue = event.target.value;
    try {
      await ajax(`/admin/plugins/sysaru-app/features/flags.json`, {
        type: "PUT",
        data: { video_allowed_extensions: newValue },
      });
      this._videoAllowedExtensions = newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }
}
