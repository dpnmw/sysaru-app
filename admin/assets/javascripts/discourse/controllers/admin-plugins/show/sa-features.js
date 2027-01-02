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
  @tracked _videoRoleForPosts = null;
  @tracked _videoRoleForMessages = null;
  @tracked _videoMaxSizeMb = null;
  @tracked _videoAllowedExtensions = null;
  @tracked _homeSlider = null;
  @tracked _relatedTopics = null;
  @tracked _membershipInProfiles = null;
  @tracked _membersNotice = null;
  @tracked _membershipAlerts = null;

  get payOn() {
    return this.model?.pay_on === true;
  }

  get pushLicense() {
    return this.model?.push_license === true;
  }

  get alertsReady() {
    return this.payOn && this.pushLicense;
  }

  get membershipInProfiles() {
    return (
      this._membershipInProfiles ?? this.model?.membership_in_profiles ?? true
    );
  }

  get membersNotice() {
    return this._membersNotice ?? this.model?.members_notice ?? true;
  }

  get membershipAlerts() {
    return this._membershipAlerts ?? this.model?.membership_alerts ?? true;
  }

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

  get videoRoleForPosts() {
    return this._videoRoleForPosts ?? this.model?.video_role_for_posts ?? true;
  }

  get videoRoleForMessages() {
    return (
      this._videoRoleForMessages ?? this.model?.video_role_for_messages ?? false
    );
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

  get homeSlider() {
    return (
      this._homeSlider ??
      this.model?.home_slider ?? {
        enabled: false,
        style: "full",
        category_id: null,
        title: "",
        count: 5,
      }
    );
  }

  get homeSliderStyles() {
    return ["full", "card"].map((value) => ({
      value,
      checked: this.homeSlider.style === value,
      title: i18n(`sysaru_app.admin.features.home_slider.${value}_title`),
      description: i18n(
        `sysaru_app.admin.features.home_slider.${value}_description`
      ),
    }));
  }

  get relatedTopics() {
    return (
      this._relatedTopics ??
      this.model?.related_topics ?? {
        source: "suggested",
        style: "card",
        ai_available: false,
      }
    );
  }

  get relatedTopicsSources() {
    return ["suggested", "ai"].map((value) => ({
      value,
      checked: this.relatedTopics.source === value,
      unavailable: value === "ai" && !this.relatedTopics.ai_available,
      title: i18n(`sysaru_app.admin.features.related_topics.${value}_title`),
      description: i18n(
        value === "ai" && !this.relatedTopics.ai_available
          ? "sysaru_app.admin.features.related_topics.ai_unavailable"
          : `sysaru_app.admin.features.related_topics.${value}_description`
      ),
    }));
  }

  get relatedTopicsStyles() {
    return ["card", "full"].map((value) => ({
      value,
      checked: this.relatedTopics.style === value,
      title: i18n(`sysaru_app.admin.features.related_topics.${value}_title`),
      description: i18n(
        `sysaru_app.admin.features.related_topics.${value}_description`
      ),
    }));
  }

  get homeSliderCounts() {
    return [3, 4, 5, 6, 7, 8, 9, 10];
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
    this._videoRoleForPosts = null;
    this._videoRoleForMessages = null;
    this._videoMaxSizeMb = null;
    this._videoAllowedExtensions = null;
    this._homeSlider = null;
    this._relatedTopics = null;
    this._membershipInProfiles = null;
    this._membersNotice = null;
    this._membershipAlerts = null;
  }

  async #put(data) {
    try {
      const response = await ajax(
        `/admin/plugins/sysaru-app/features/flags.json`,
        {
          type: "PUT",
          data,
        }
      );
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.features.saved") },
        duration: 2000,
      });
      return response;
    } catch (e) {
      popupAjaxError(e);
      return null;
    }
  }

  async #putHomeSlider(changes) {
    const response = await this.#put({ home_slider: changes });
    if (response?.home_slider) {
      this._homeSlider = response.home_slider;
    }
    return response;
  }

  async #putRelatedTopics(changes) {
    const response = await this.#put({ related_topics: changes });
    if (response?.related_topics) {
      this._relatedTopics = response.related_topics;
    }
    return response;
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
  async toggleMembershipInProfiles(event) {
    const newValue = !this.membershipInProfiles;
    if (await this.#put({ membership_in_profiles: newValue })) {
      this._membershipInProfiles = newValue;
    }
    event.target.checked = this.membershipInProfiles;
  }

  @action
  async toggleMembersNotice(event) {
    const newValue = !this.membersNotice;
    if (await this.#put({ members_notice: newValue })) {
      this._membersNotice = newValue;
    }
    event.target.checked = this.membersNotice;
  }

  @action
  async toggleMembershipAlerts(event) {
    const newValue = !this.membershipAlerts;
    if (await this.#put({ membership_alerts: newValue })) {
      this._membershipAlerts = newValue;
    }
    event.target.checked = this.membershipAlerts;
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
  async toggleVideoRoleForPosts(event) {
    const newValue = !this.videoRoleForPosts;
    if (await this.#put({ video_role_for_posts: newValue })) {
      this._videoRoleForPosts = newValue;
    }
    event.target.checked = this.videoRoleForPosts;
  }

  @action
  async toggleVideoRoleForMessages(event) {
    const newValue = !this.videoRoleForMessages;
    if (await this.#put({ video_role_for_messages: newValue })) {
      this._videoRoleForMessages = newValue;
    }
    event.target.checked = this.videoRoleForMessages;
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

  @action
  async toggleHomeSlider(event) {
    await this.#putHomeSlider({ enabled: !this.homeSlider.enabled });
    event.target.checked = this.homeSlider.enabled;
  }

  @action
  async setHomeSliderStyle(style) {
    if (this.homeSlider.style === style) {
      return;
    }
    await this.#putHomeSlider({ style });
  }

  @action
  async setHomeSliderCategory(categoryId) {
    await this.#putHomeSlider({ category_id: categoryId ?? "" });
  }

  @action
  async updateHomeSliderTitle(event) {
    await this.#putHomeSlider({ title: event.target.value });
    event.target.value = this.homeSlider.title;
  }

  @action
  async updateHomeSliderCount(event) {
    await this.#putHomeSlider({ count: event.target.value });
    event.target.value = this.homeSlider.count;
  }

  @action
  async setRelatedTopicsSource(option) {
    if (option.unavailable || this.relatedTopics.source === option.value) {
      return;
    }
    await this.#putRelatedTopics({ source: option.value });
  }

  @action
  async setRelatedTopicsStyle(style) {
    if (this.relatedTopics.style === style) {
      return;
    }
    await this.#putRelatedTopics({ style });
  }
}
