import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { trustHTML } from "@ember/template";
import moment from "moment";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class SaNotificationsController extends Controller {
  @service dialog;
  @service toasts;

  @tracked stats = null;
  @tracked searchUsername = "";
  @tracked searchResults = [];
  @tracked isSearching = false;
  @tracked hasSearched = false;
  @tracked isActivating = false;
  @tracked isRechecking = false;
  @tracked isRefreshingQuota = false;
  @tracked isSavingRelay = false;
  @tracked isCleaning = false;
  @tracked busySubscriptionId = null;
  @tracked _pushEnabled = null;

  @tracked _activated = null;
  @tracked _licenseKey = "";

  @tracked _customUrl = null;
  @tracked _urlSet = null;
  @tracked _relayToken = null;
  @tracked _tokenSet = null;
  @tracked _relayMode = null;
  @tracked _provisioned = null;

  @tracked _quota = null;

  get pushNotificationsEnabled() {
    return this._pushEnabled ?? this.model?.push_notifications_enabled ?? false;
  }

  get computedStats() {
    return (
      this.stats ??
      this.model?.stats ?? { total: 0, ios: 0, android: 0, macos: 0 }
    );
  }

  get relaySupported() {
    return true;
  }

  get pushActivated() {
    return this._activated ?? this.model?.push_activated ?? false;
  }

  // Managed needs activation; self hosted needs a saved address.
  get pushAvailable() {
    return this.usingCustomRelay ? this.customRelayReady : this.pushActivated;
  }

  get pushLocked() {
    return !this.pushAvailable;
  }

  // Only managed delivery reports an allowance.
  get showAllowance() {
    return this.pushActivated && !this.usingCustomRelay;
  }

  get quota() {
    return this._quota ?? this.model?.push_quota ?? {};
  }

  get quotaReported() {
    return Boolean(this.quota?.checked_at);
  }

  get quotaPending() {
    return !this.quotaReported;
  }

  get quotaDailyOnly() {
    return this.quotaReported && !this.quotaMonthly;
  }

  get quotaMonthly() {
    const q = this.quota;
    return typeof q?.monthly_limit === "number" && q.monthly_limit > 0;
  }

  // A null limit means no cap was reported.
  get quotaCapped() {
    const q = this.quota;
    return (
      this.quotaMonthly ||
      (q && typeof q.daily_limit === "number" && q.daily_limit > 0)
    );
  }

  get quotaPercent() {
    const q = this.quota;
    const pct = this.quotaMonthly ? q.monthly_percent_used : q?.percent_used;
    return typeof pct === "number" ? Math.max(0, Math.min(100, pct)) : 0;
  }

  get quotaCount() {
    return this.quotaMonthly ? this.quota.sends_month : this.quota.sends_today;
  }

  get quotaOfLabel() {
    const q = this.quota;
    return this.quotaMonthly
      ? i18n("sysaru_app.admin.notifications.allowance.of_month", {
          limit: q.monthly_limit,
        })
      : i18n("sysaru_app.admin.notifications.allowance.of_today", {
          limit: q.daily_limit,
        });
  }

  get quotaRemainingLabel() {
    const q = this.quota;
    return i18n("sysaru_app.admin.notifications.allowance.remaining", {
      count: this.quotaMonthly ? q.monthly_remaining : q.remaining,
    });
  }

  get quotaTitle() {
    return i18n(
      this.quotaDailyOnly
        ? "sysaru_app.admin.notifications.allowance.title"
        : "sysaru_app.admin.notifications.allowance.monthly_title"
    );
  }

  get quotaDescription() {
    return i18n(
      this.quotaDailyOnly
        ? "sysaru_app.admin.notifications.allowance.description"
        : "sysaru_app.admin.notifications.allowance.monthly_description"
    );
  }

  get quotaExhaustedLabel() {
    return i18n(
      this.quotaMonthly
        ? "sysaru_app.admin.notifications.allowance.month_exhausted"
        : "sysaru_app.admin.notifications.allowance.exhausted"
    );
  }

  get quotaNearLimitLabel() {
    return i18n(
      this.quotaMonthly
        ? "sysaru_app.admin.notifications.allowance.month_near_limit"
        : "sysaru_app.admin.notifications.allowance.near_limit"
    );
  }

  get fairUseLabel() {
    const q = this.quota;
    if (!this.quotaMonthly || typeof q.daily_limit !== "number") {
      return null;
    }
    return i18n("sysaru_app.admin.notifications.allowance.fair_use_today", {
      count: q.sends_today ?? 0,
      limit: q.daily_limit,
    });
  }

  get fairUseOver() {
    return this.quotaMonthly && (this.quota.percent_used ?? 0) >= 100;
  }

  get quotaNearLimit() {
    return this.quotaCapped && this.quotaPercent >= 80;
  }

  get quotaExhausted() {
    return this.quotaCapped && this.quotaPercent >= 100;
  }

  // Paused is its own state, separate from lapsed.
  get pushPaused() {
    return this.quota?.paused === true;
  }

  get quotaBarStyle() {
    return trustHTML(`width: ${this.quotaPercent}%`);
  }

  get quotaBarClass() {
    if (this.quotaExhausted) {
      return "sa-quota__fill--full";
    }
    return this.quotaNearLimit ? "sa-quota__fill--warn" : "sa-quota__fill--ok";
  }

  get pushProvisioned() {
    // Missing (older server payloads) counts as provisioned.
    return this._provisioned ?? this.model?.push_provisioned ?? true;
  }

  // Self hosted never pends: the address is supplied here.
  get pendingProvisioning() {
    return (
      this.pushActivated && !this.pushProvisioned && !this.usingCustomRelay
    );
  }

  get pushStatus() {
    return this.model?.push_status ?? {};
  }

  get pushExpiresAt() {
    return this.pushStatus?.expires_at ?? null;
  }

  get pushExpiresLabel() {
    const value = this.pushExpiresAt;
    if (!value) {
      return null;
    }
    const date = moment(value);
    return date.isValid() ? date.format("LL") : value;
  }

  get licenseKey() {
    return this._licenseKey;
  }

  get relayMode() {
    return this._relayMode ?? this.model?.push_relay_mode ?? "provisioned";
  }

  get usingCustomRelay() {
    return this.relayMode === "custom";
  }

  // The input starts empty. The saved address is never sent to the page;
  // the tab only knows whether one is saved.
  get customUrl() {
    return this._customUrl ?? "";
  }

  get customRelayReady() {
    return this._urlSet ?? this.model?.push_relay_custom_url_set ?? false;
  }

  get relaySettingsSaved() {
    return this.customRelayReady || this.relayTokenSet;
  }

  // Mirrors the server check: http(s) with a host.
  isUsableRelayUrl(value) {
    return /^https?:\/\/[^\s/:]+/i.test((value || "").trim());
  }

  get relayToken() {
    return this._relayToken ?? "";
  }

  get relayTokenSet() {
    return this._tokenSet ?? this.model?.push_relay_token_set ?? false;
  }

  get relayTokenPlaceholder() {
    return this.relayTokenSet
      ? "••••••••••••••••"
      : i18n("sysaru_app.admin.notifications.setup.relay_token_placeholder");
  }

  resetState() {
    this.stats = null;
    this.searchUsername = "";
    this.searchResults = [];
    this.hasSearched = false;
    this.busySubscriptionId = null;
    this._pushEnabled = null;
    this._activated = null;
    this._licenseKey = "";
    this._customUrl = null;
    this._urlSet = null;
    this._relayToken = null;
    this._tokenSet = null;
    this._relayMode = null;
    this._provisioned = null;
    this._quota = null;
  }

  @action
  updateLicenseKey(event) {
    this._licenseKey = event.target.value;
  }

  @action
  async activateRelay() {
    const key = (this._licenseKey || "").trim();
    if (!key) {
      return;
    }
    this.isActivating = true;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/relay/activate.json`,
        { type: "POST", data: { license_key: key } }
      );
      if (res.active) {
        this._activated = true;
        this._provisioned = res.status?.provisioned !== false;
        this._relayMode = "provisioned";
        this._licenseKey = "";
        this.toasts.success({
          data: {
            message: i18n("sysaru_app.admin.notifications.push_activated"),
          },
          duration: 2500,
        });
      }
    } catch (e) {
      const err = e?.jqXHR?.responseJSON?.error;
      const key2 = `sysaru_app.admin.notifications.activate_error.${err ?? "generic"}`;
      this.toasts.error({
        data: {
          message: i18n(key2, {
            defaultValue: i18n(
              "sysaru_app.admin.notifications.activate_error.generic"
            ),
          }),
        },
        duration: 4000,
      });
    } finally {
      this.isActivating = false;
    }
  }

  @action
  async recheckRelay() {
    this.isRechecking = true;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/relay/recheck.json`,
        { type: "POST" }
      );
      this._activated = res.active === true;
      this._provisioned = res.provisioned === true;
      if (res.provisioned) {
        this.toasts.success({
          data: {
            message: i18n("sysaru_app.admin.notifications.recheck_ready"),
          },
          duration: 3000,
        });
      } else {
        this.toasts.default({
          data: {
            message: i18n("sysaru_app.admin.notifications.recheck_pending"),
          },
          duration: 3500,
        });
      }
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isRechecking = false;
    }
  }

  @action
  async refreshQuota() {
    this.isRefreshingQuota = true;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/quota/refresh.json`,
        { type: "POST" }
      );
      this._quota = res.quota ?? {};
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isRefreshingQuota = false;
    }
  }

  @action
  clearRelay() {
    this.dialog.deleteConfirm({
      message: i18n("sysaru_app.admin.notifications.clear_relay_confirm"),
      confirmButtonLabel: "sysaru_app.admin.notifications.clear_relay",
      didConfirm: () => this.#clearRelay(),
    });
  }

  async #clearRelay() {
    this.isSavingRelay = true;
    try {
      await ajax(`/admin/plugins/sysaru-app/notifications/relay/clear.json`, {
        type: "POST",
      });
      this._activated = false;
      if (!this.usingCustomRelay) {
        this._pushEnabled = false;
      }
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.push_cleared") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isSavingRelay = false;
    }
  }

  @action
  async setRelayMode(mode) {
    const next = mode === "custom" ? "custom" : "provisioned";
    const previous = this._relayMode;
    this._relayMode = next;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/settings.json`,
        {
          type: "PUT",
          data: { push_relay_mode: next },
        }
      );
      this._pushEnabled = res.push_notifications_enabled === true;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.relay_saved") },
        duration: 2000,
      });
    } catch (e) {
      this._relayMode = previous;
      popupAjaxError(e);
    }
  }

  @action
  updateCustomUrl(event) {
    this._customUrl = event.target.value;
  }

  @action
  updateRelayToken(event) {
    this._relayToken = event.target.value;
  }

  @action
  async saveRelay() {
    if (this.isSavingRelay) {
      return;
    }
    const url = (this._customUrl || "").trim();
    const token = (this._relayToken || "").trim();

    if (url && !this.isUsableRelayUrl(url)) {
      this.toasts.error({
        data: {
          message: i18n("sysaru_app.admin.notifications.relay_url_invalid"),
        },
        duration: 3500,
      });
      return;
    }

    // Only what was typed is sent, so saving a new token alone keeps the
    // saved address, and an empty box never wipes it.
    const data = { push_relay_mode: "custom" };
    if (url) {
      data.push_relay_custom_url = url;
    }
    if (token) {
      data.push_relay_token = token;
    }

    this.isSavingRelay = true;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/settings.json`,
        {
          type: "PUT",
          data,
        }
      );
      this._relayMode = "custom";
      this._urlSet = res.push_relay_custom_url_set === true;
      this._tokenSet = res.push_relay_token_set === true;
      this._pushEnabled = res.push_notifications_enabled === true;
      this._customUrl = null;
      this._relayToken = null;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.relay_saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isSavingRelay = false;
    }
  }

  @action
  clearRelaySettings() {
    this.dialog.deleteConfirm({
      message: i18n(
        "sysaru_app.admin.notifications.clear_relay_settings_confirm"
      ),
      confirmButtonLabel: "sysaru_app.admin.notifications.clear_relay_settings",
      didConfirm: () => this.#clearRelaySettings(),
    });
  }

  async #clearRelaySettings() {
    this.isSavingRelay = true;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/settings.json`,
        {
          type: "PUT",
          data: { push_relay_custom_url: "", push_relay_token_clear: true },
        }
      );
      this._urlSet = false;
      this._tokenSet = false;
      this._pushEnabled = res.push_notifications_enabled === true;
      this._customUrl = null;
      this._relayToken = null;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.relay_cleared") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isSavingRelay = false;
    }
  }

  @action
  async clearRelayToken() {
    if (this.isSavingRelay) {
      return;
    }
    this.isSavingRelay = true;
    try {
      await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: { push_relay_token_clear: true },
      });
      this._tokenSet = false;
      this._relayToken = null;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.token_cleared") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isSavingRelay = false;
    }
  }

  @action
  async togglePushNotifications(event) {
    if (!this.pushAvailable) {
      return;
    }
    const newValue = !this.pushNotificationsEnabled;
    try {
      const res = await ajax(
        `/admin/plugins/sysaru-app/notifications/settings.json`,
        { type: "PUT", data: { push_notifications_enabled: newValue } }
      );
      this._pushEnabled = res.push_notifications_enabled ?? newValue;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.setting_saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      if (event?.target) {
        event.target.checked = this.pushNotificationsEnabled;
      }
    }
  }

  @action
  updateSearchUsername(event) {
    this.searchUsername = event.target.value;
  }

  @action
  async searchDevices() {
    if (!this.searchUsername.trim()) {
      return;
    }
    this.isSearching = true;
    this.hasSearched = false;
    try {
      const result = await ajax(
        `/admin/plugins/sysaru-app/notifications/search.json`,
        { type: "GET", data: { username: this.searchUsername.trim() } }
      );
      this.searchResults = result.subscriptions;
      this.hasSearched = true;
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isSearching = false;
    }
  }

  @action
  removeSubscription(subscription) {
    if (this.busySubscriptionId) {
      return;
    }
    this.dialog.deleteConfirm({
      message: i18n("sysaru_app.admin.notifications.remove_confirm", {
        username: subscription.username,
        platform: subscription.platform,
      }),
      didConfirm: () => this.#removeSubscription(subscription),
    });
  }

  async #removeSubscription(subscription) {
    this.busySubscriptionId = subscription.id;
    try {
      await ajax(
        `/admin/plugins/sysaru-app/notifications/subscriptions/${subscription.id}.json`,
        { type: "DELETE" }
      );
      this.searchResults = this.searchResults.filter(
        (s) => s.id !== subscription.id
      );
      this.stats = {
        ...this.computedStats,
        total: Math.max(0, this.computedStats.total - 1),
        [subscription.platform]: Math.max(
          0,
          this.computedStats[subscription.platform] - 1
        ),
      };
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.removed") },
        duration: 2000,
      });
    } catch (e) {
      const code = e?.jqXHR?.responseJSON?.code;
      const message = e?.jqXHR?.responseJSON?.error;

      if (code === "subscription_missing") {
        this.toasts.warning({
          data: {
            message:
              message ||
              i18n("sysaru_app.admin.notifications.subscription_missing"),
          },
          duration: 3000,
        });
      } else {
        popupAjaxError(e);
      }
    } finally {
      this.busySubscriptionId = null;
      if (this.searchUsername.trim()) {
        try {
          await this.searchDevices();
        } catch {}
      }
    }
  }

  @action
  async sendTestPush(subscription) {
    if (this.busySubscriptionId) {
      return;
    }
    this.busySubscriptionId = subscription.id;
    try {
      await ajax(`/admin/plugins/sysaru-app/notifications/test.json`, {
        type: "POST",
        data: { subscription_id: subscription.id },
      });
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.test_sent") },
        duration: 2000,
      });
    } catch (e) {
      const code = e?.jqXHR?.responseJSON?.code;
      const message = e?.jqXHR?.responseJSON?.error;

      if (code === "subscription_missing") {
        this.toasts.warning({
          data: {
            message:
              message ||
              i18n("sysaru_app.admin.notifications.subscription_missing"),
          },
          duration: 3000,
        });
      } else {
        popupAjaxError(e);
      }
    } finally {
      this.busySubscriptionId = null;
      if (this.searchUsername.trim()) {
        try {
          await this.searchDevices();
        } catch {}
      }
    }
  }

  @action
  async runCleanup() {
    if (this.isCleaning) {
      return;
    }
    this.isCleaning = true;
    try {
      const result = await ajax(
        `/admin/plugins/sysaru-app/notifications/cleanup.json`,
        { type: "POST" }
      );
      const settings = await ajax(
        `/admin/plugins/sysaru-app/notifications/settings.json`
      );
      this.stats = settings.stats ?? this.computedStats;
      this.toasts.success({
        data: {
          message: i18n("sysaru_app.admin.notifications.cleanup_complete", {
            count: result.deleted,
          }),
        },
        duration: 3000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.isCleaning = false;
    }
  }
}
