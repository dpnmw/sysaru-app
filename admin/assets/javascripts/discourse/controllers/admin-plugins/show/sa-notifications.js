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
  @tracked _activated = null;
  @tracked _licenseKey = "";
  @tracked isActivating = false;
  @tracked _customUrl = null;
  @tracked _relayToken = null;
  @tracked _maskedOverride = null;
  @tracked _cleared = false;
  @tracked _relayMode = null;

  get pushNotificationsEnabled() {
    return this._pushEnabled ?? this.model?.push_notifications_enabled ?? false;
  }

  get computedStats() {
    return (
      this.stats ??
      this.model?.stats ?? { total: 0, ios: 0, android: 0, macos: 0 }
    );
  }

  // The relay is always the delivery path — kept as a getter so the template
  // gate stays declarative.
  get relaySupported() {
    return true;
  }

  // Push add-on activation state — the master unlock for this tab (toggle,
  // devices, and user search are all gated on it).
  get pushActivated() {
    return this._activated ?? this.model?.push_activated ?? false;
  }

  // Convenience inverse for disabling the push toggle while unactivated.
  get pushLocked() {
    return !this.pushActivated;
  }

  get pushStatus() {
    return this.model?.push_status ?? {};
  }

  // When the push add-on's licence expires (raw datetime from acmanager, shown
  // like the Team Access licence expiry). Null for perpetual licences.
  get pushExpiresAt() {
    return this.pushStatus?.expires_at ?? null;
  }

  get licenseKey() {
    return this._licenseKey;
  }

  // Relay delivery mode: "provisioned" (managed URL, hidden) or "custom".
  get relayMode() {
    return this._relayMode ?? this.model?.push_relay_mode ?? "provisioned";
  }

  get usingCustomRelay() {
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

  // The token input's placeholder: the masked saved token when one is set, so
  // the field reads as "filled" without ever exposing the secret.
  get relayTokenPlaceholder() {
    return this.relayTokenSet
      ? this.relayTokenMasked
      : "Bearer token (optional)";
  }

  @action
  updateLicenseKey(event) {
    this._licenseKey = event.target.value;
  }

  // Unlock: send the push license key to the plugin, which activates against
  // acmanager (capturing this forum's egress IP) and auto-populates the relay
  // URL + token on success.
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
        // Activation populates the hidden PROVISIONED relay — never the admin's
        // custom URL. Default delivery back to the managed relay on activate.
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

  // Clear the add-on locally (drops the stored relay URL + token). Re-locks the
  // section. Does not revoke the license at acmanager.
  @action
  async clearRelay() {
    try {
      await ajax(
        `/admin/plugins/sysaru-app/notifications/relay/clear.json`,
        { type: "POST" }
      );
      this._activated = false;
      this._customUrl = "";
      this._maskedOverride = null;
      this._cleared = true;
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.notifications.push_cleared") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    }
  }

  // Switch relay mode and persist immediately, so the sender picks up the
  // provisioned vs custom URL without needing a separate save.
  @action
  async setRelayMode(mode) {
    const next = mode === "custom" ? "custom" : "provisioned";
    this._relayMode = next;
    try {
      await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: { push_relay_mode: next },
      });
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
      await ajax(`/admin/plugins/sysaru-app/notifications/settings.json`, {
        type: "PUT",
        data: {
          push_relay_mode: "custom",
          push_relay_custom_url: this.customUrl,
          push_relay_token: this.relayToken,
        },
      });
      this._relayMode = "custom";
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
    // Hard gate — push can only be enabled once the service is activated.
    if (!this.pushActivated) {
      return;
    }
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
