import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class SaNotificationsController extends Controller {
  @service toasts;

  @tracked _pushEnabled = null;
  @tracked stats = null;
  @tracked searchUsername = "";
  @tracked searchResults = [];
  @tracked isSearching = false;
  @tracked hasSearched = false;
  @tracked _relayMode = null;
  @tracked _customUrl = null;
  @tracked _relayToken = null;
  @tracked _maskedOverride = null;
  @tracked _cleared = false;

  get pushNotificationsEnabled() {
    return this._pushEnabled ?? this.model?.push_notifications_enabled ?? false;
  }

  get computedStats() {
    return (
      this.stats ??
      this.model?.stats ?? { total: 0, ios: 0, android: 0, macos: 0 }
    );
  }

  get pushProvider() {
    return this.model?.push_provider ?? "fcm";
  }

  get isFcmProvider() {
    return this.pushProvider === "fcm";
  }

  get relayMode() {
    return this._relayMode ?? this.model?.push_relay_mode ?? "sysaru";
  }

  get isSysaruRelay() {
    return this.relayMode === "sysaru";
  }

  get isCustomRelay() {
    return this.relayMode === "custom";
  }

  get customUrl() {
    return this._customUrl ?? this.model?.push_relay_custom_url ?? "";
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

  @action
  selectRelayMode(mode) {
    this._relayMode = mode;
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
      await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: {
          push_relay_mode: this.relayMode,
          push_relay_custom_url: this.customUrl,
          push_relay_token: this.relayToken,
        },
      });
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
    const newValue = !this.pushNotificationsEnabled;
    try {
      await ajax(
        `/admin/plugins/sysaru-app/notifications/settings.json`,
        { type: "PUT", data: { push_notifications_enabled: newValue } }
      );
      this._pushEnabled = newValue;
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
      // Always refresh the search so deleted subscriptions disappear from the UI.
      if (this.searchUsername.trim()) {
        try {
          await this.searchDevices();
        } catch {
          // Non-fatal; the admin can manually re-search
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
      // Always refresh the search so stale subscriptions (e.g. from a logout/
      // login cycle) disappear from the UI automatically.
      if (this.searchUsername.trim()) {
        try {
          await this.searchDevices();
        } catch {
          // Non-fatal; the admin can manually re-search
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
