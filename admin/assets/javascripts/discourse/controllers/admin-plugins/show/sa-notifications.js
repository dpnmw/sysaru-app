import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { htmlSafe } from "@ember/template";
import { i18n } from "discourse-i18n";

export default class SaNotificationsController extends Controller {
  @service toasts;

  @tracked _pushEnabled = null;
  @tracked stats = null;
  @tracked searchUsername = "";
  @tracked searchResults = [];
  @tracked isSearching = false;
  @tracked hasSearched = false;
  @tracked _activated = null;
  @tracked _licenseKey = "";
  @tracked isActivating = false;
  @tracked _customUrl = null;
  @tracked _savedCustomUrl = null;
  @tracked _relayToken = null;
  @tracked _maskedOverride = null;
  @tracked _cleared = false;
  @tracked _relayMode = null;
  @tracked _provisioned = null;
  @tracked isRechecking = false;
  @tracked _quota = null;
  @tracked isRefreshingQuota = false;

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

  // Managed delivery needs an active licence. Self hosted delivery needs a
  // saved relay address and no licence at all.
  get pushAvailable() {
    return this.usingCustomRelay ? this.customRelayReady : this.pushActivated;
  }

  get pushLocked() {
    return !this.pushAvailable;
  }

  // The allowance comes from acmanager, which only knows managed forums.
  get showAllowance() {
    return this.pushActivated && !this.usingCustomRelay;
  }

  get quota() {
    return this._quota ?? this.model?.push_quota ?? {};
  }

  // A daily cap is only meaningful once acmanager has reported one. White-label
  // and untiered products come back with daily_limit null, meaning uncapped.
  get quotaCapped() {
    const q = this.quota;
    return q && typeof q.daily_limit === "number" && q.daily_limit > 0;
  }

  get quotaPercent() {
    const q = this.quota;
    return typeof q?.percent_used === "number"
      ? Math.max(0, Math.min(100, q.percent_used))
      : 0;
  }

  get quotaNearLimit() {
    return this.quotaCapped && this.quotaPercent >= 80;
  }

  get quotaExhausted() {
    return this.quotaCapped && this.quotaPercent >= 100;
  }

  // Push switched off for this forum at the portal, distinct from a licence that
  // has lapsed or expired. Worth its own state because the remedy is different:
  // a lapsed licence needs paying, a pause needs a conversation.
  get pushPaused() {
    return this.quota?.paused === true;
  }

  get quotaBarStyle() {
    return htmlSafe(`width: ${this.quotaPercent}%`);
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

  // Active license waiting on its managed relay. Custom mode never pends:
  // the admin supplies the relay themselves.
  get pendingProvisioning() {
    return this.pushActivated && !this.pushProvisioned && !this.usingCustomRelay;
  }

  get pushStatus() {
    return this.model?.push_status ?? {};
  }

  get pushExpiresAt() {
    return this.pushStatus?.expires_at ?? null;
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

  get customUrl() {
    return this._customUrl ?? this.model?.push_relay_custom_url ?? "";
  }

  get savedCustomUrl() {
    return this._savedCustomUrl ?? this.model?.push_relay_custom_url ?? "";
  }

  // Mirrors PushLicense.usable_relay_url? on the server: http(s) with a host.
  get customRelayReady() {
    return /^https?:\/\/[^\s/:]+/i.test(this.savedCustomUrl.trim());
  }

  get relayToken() {
    return this._relayToken ?? "";
  }

  get relayTokenSet() {
    if (this._cleared) {
      return false;
    }
    return this._maskedOverride != null || (this.model?.push_relay_token_set ?? false);
  }

  get relayTokenMasked() {
    if (this._cleared) {
      return "";
    }
    return this._maskedOverride ?? this.model?.push_relay_token_masked ?? "";
  }

  get relayTokenPlaceholder() {
    return this.relayTokenSet
      ? this.relayTokenMasked
      : "Bearer token (optional)";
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
          data: { message: i18n("sysaru_app.admin.notifications.push_activated") },
          duration: 2500,
        });
      }
    } catch (e) {
      const err = e?.jqXHR?.responseJSON?.error;
      const key2 = `sysaru_app.admin.notifications.activate_error.${err ?? "generic"}`;
      this.toasts.error({
        data: {
          message: i18n(key2, {
            defaultValue: i18n("sysaru_app.admin.notifications.activate_error.generic"),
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
          data: { message: i18n("sysaru_app.admin.notifications.recheck_ready") },
          duration: 3000,
        });
      } else {
        this.toasts.default({
          data: { message: i18n("sysaru_app.admin.notifications.recheck_pending") },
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
  async clearRelay() {
    try {
      await ajax(
        `/admin/plugins/sysaru-app/notifications/relay/clear.json`,
        { type: "POST" }
      );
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
    }
  }

  @action
  async setRelayMode(mode) {
    const next = mode === "custom" ? "custom" : "provisioned";
    this._relayMode = next;
    try {
      const res = await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: { push_relay_mode: next },
      });
      this._pushEnabled = res.push_notifications_enabled === true;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.relay_saved") },
        duration: 2000,
      });
    } catch (e) {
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
    try {
      const res = await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: {
          push_relay_mode: "custom",
          push_relay_custom_url: this.customUrl,
          push_relay_token: this.relayToken,
        },
      });
      this._relayMode = "custom";
      this._savedCustomUrl = (this.customUrl || "").trim();
      this._pushEnabled = res.push_notifications_enabled === true;
      const t = this._relayToken;
      if (t && t.length > 8) {
        this._maskedOverride = `${t.slice(0, 4)}${"*".repeat(24)}${t.slice(-4)}`;
        this._cleared = false;
      }
      this._relayToken = null;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.relay_saved") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async clearRelayToken() {
    try {
      await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: { push_relay_token_clear: true },
      });
      this._cleared = true;
      this._maskedOverride = null;
      this._relayToken = null;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.token_cleared") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  @action
  async togglePushNotifications() {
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
    }
  }

  @action
  updateSearchUsername(event) {
    this.searchUsername = event.target.value;
  }

  @action
  async searchDevices() {
    if (!this.searchUsername.trim()) return;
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
  async removeSubscription(subscription) {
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
      if (this.searchUsername.trim()) {
        try {
          await this.searchDevices();
        } catch {
        }
      }
    }
  }

  @action
  async sendTestPush(subscription) {
    try {
      await ajax(
        `/admin/plugins/sysaru-app/notifications/test.json`,
        { type: "POST", data: { subscription_id: subscription.id } }
      );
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
      if (this.searchUsername.trim()) {
        try {
          await this.searchDevices();
        } catch {
        }
      }
    }
  }

  @action
  async runCleanup() {
    try {
      const result = await ajax(
        `/admin/plugins/sysaru-app/notifications/cleanup.json`,
        { type: "POST" }
      );
      this.stats = {
        ...this.computedStats,
        total: Math.max(0, this.computedStats.total - result.deleted),
      };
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
    }
  }
}
