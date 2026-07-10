import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import { service } from "@ember/service";
import { htmlSafe } from "@ember/template";
import { ajax } from "discourse/lib/ajax";
import APP_VERSION from "./sa-version";
import SaPageLayout from "./sa-page-layout";

const BASE = "/admin/plugins/sysaru-app/license";
const REPO = "https://github.com/dpnmw/sysaru-app";

const ICONS = {
  lock: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0110 0v4"/></svg>',
  list: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="8" y1="6" x2="21" y2="6"/><line x1="8" y1="12" x2="21" y2="12"/><line x1="8" y1="18" x2="21" y2="18"/><line x1="3" y1="6" x2="3.01" y2="6"/><line x1="3" y1="12" x2="3.01" y2="12"/><line x1="3" y1="18" x2="3.01" y2="18"/></svg>',
  about:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="10"/><line x1="12" y1="16" x2="12" y2="12"/><line x1="12" y1="8" x2="12.01" y2="8"/></svg>',
};

function iconHtml(name) {
  return htmlSafe(ICONS[name] || "");
}

export default class SysaruLicensed extends Component {
  @service toasts;
  @tracked license = null;
  @tracked licenseKey = "";
  @tracked activating = false;
  @tracked checking = false;
  @tracked resetting = false;
  @tracked confirmingReset = false;
  @tracked licenseError = null;

  constructor() {
    super(...arguments);
    this.fetchLicense();
  }

  async fetchLicense() {
    try {
      this.license = await ajax(`${BASE}/status.json`);
    } catch {
      this.license = { active: false, status: "inactive" };
    }
  }

  // ── Derived state ──

  get isLicensed() {
    return this.license?.active === true;
  }

  get hasLicenseKey() {
    return !!this.license?.license_key_masked;
  }

  get needsKeyInput() {
    return this.license && !this.hasLicenseKey;
  }

  get statusLabel() {
    if (!this.license) {
      return "Loading…";
    }
    const labels = {
      active: "Active",
      inactive: "Inactive",
      suspended: "Suspended",
      pending: "Pending",
      expired: "Expired",
    };
    return (
      labels[this.license.status] || (this.license.active ? "Active" : "Inactive")
    );
  }

  get statusClass() {
    if (!this.license) {
      return "";
    }
    const s = this.license.status || (this.license.active ? "active" : "inactive");
    return `sa-licensed__status--${s}`;
  }

  get stateMessage() {
    if (!this.license || !this.hasLicenseKey || this.isLicensed) {
      return null;
    }
    // Prefer acmanager's exact reason (domain mismatch, wrong plugin, expired,
    // deactivated, …) so the admin knows precisely why it's not active.
    if (this.license.error) {
      return this.license.error;
    }
    switch (this.license.status) {
      case "inactive":
        return "This forum's licence has been deactivated. Contact support if you believe this is an error.";
      case "suspended":
        return "This forum's licence has been suspended. Please contact support to resolve.";
      case "pending":
        return "Payment required to activate this forum's licence.";
      case "expired":
        return "This forum's licence has expired. Renew to restore the Admin Dashboard.";
      default:
        return "This forum's licence is not active. Check the licence key and the domain it is registered to.";
    }
  }

  get tierLabel() {
    if (!this.license?.tier) {
      return null;
    }
    return this.license.tier === "trial" ? "Trial" : "Premium";
  }

  get tierClass() {
    if (!this.license?.tier) {
      return "";
    }
    return this.license.tier === "trial"
      ? "sa-licensed__tier--trial"
      : "sa-licensed__tier--premium";
  }

  get isExpired() {
    return this.license?.status === "expired";
  }

  get expiresLabel() {
    return this.isExpired ? "Expired" : "Expires";
  }

  get expiresDesc() {
    return this.isExpired
      ? "When this forum's licence expired"
      : "When this forum's licence expires";
  }

  get showCheckButton() {
    return this.hasLicenseKey;
  }

  get safeModeUrl() {
    return `${window.location.origin}/?safe_mode=no_plugins`;
  }

  get readmeUrl() {
    return REPO;
  }

  get changelogUrl() {
    return `${REPO}/releases`;
  }

  // ── Actions ──

  @action
  updateLicenseKey(event) {
    this.licenseKey = event.target.value;
    this.licenseError = null;
  }

  @action
  async activateLicense() {
    if (!this.licenseKey.trim()) {
      return;
    }
    this.activating = true;
    this.licenseError = null;
    try {
      this.license = await ajax(`${BASE}/activate.json`, {
        type: "POST",
        data: { license_key: this.licenseKey.trim() },
      });
      if (this.license.active) {
        this.licenseKey = "";
        this.toasts.success({
          data: { message: "Licence activated" },
          duration: 3000,
        });
        window.location.reload();
      } else {
        const msg = this.license.error || "Licence is not active.";
        this.licenseError = msg;
        this.toasts.error({ data: { message: msg }, duration: 5000 });
      }
    } catch (e) {
      const msg =
        e.jqXHR?.responseJSON?.error ||
        "Activation failed. Please check your licence key.";
      this.licenseError = msg;
      this.toasts.error({ data: { message: msg }, duration: 5000 });
    } finally {
      this.activating = false;
    }
  }

  @action
  async checkLicense() {
    this.checking = true;
    this.licenseError = null;
    try {
      this.license = await ajax(`${BASE}/check.json`, { type: "POST" });
      if (this.license.active) {
        this.toasts.success({
          data: { message: "Licence is valid and active" },
          duration: 3000,
        });
      } else {
        const msg = this.license.error || "Licence is inactive.";
        this.licenseError = msg;
        this.toasts.error({ data: { message: msg }, duration: 5000 });
      }
    } catch {
      this.licenseError = "Unable to verify licence. Please try again later.";
      this.toasts.error({
        data: { message: this.licenseError },
        duration: 5000,
      });
    } finally {
      this.checking = false;
    }
  }

  @action
  requestResetLicense() {
    this.confirmingReset = true;
    this.licenseError = null;
  }

  @action
  cancelResetLicense() {
    this.confirmingReset = false;
  }

  @action
  async resetLicense() {
    this.resetting = true;
    this.licenseError = null;
    try {
      this.license = await ajax(`${BASE}/reset.json`, { type: "POST" });
      this.licenseKey = "";
      this.confirmingReset = false;
      this.toasts.success({
        data: { message: "Licence key cleared" },
        duration: 3000,
      });
    } catch (e) {
      const msg = e.jqXHR?.responseJSON?.error || "Failed to reset licence.";
      this.licenseError = msg;
      this.toasts.error({ data: { message: msg }, duration: 5000 });
    } finally {
      this.resetting = false;
    }
  }

  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.licensed.title"
      @descriptionLabel="sysaru_app.admin.licensed.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path
            d="M480-80.67q-139.67-35-229.83-161.5Q160-368.67 160-520.67v-240l320-120 320 120v240q0 152-90.17 278.5Q619.67-115.67 480-80.67Zm0-69.33q111.33-36.33 182.33-139.67 71-103.33 71-231v-193.66L480-809.67l-253.33 95.34v193.66q0 127.67 71 231Q368.67-186.33 480-150Z"
          />
        </svg>
      </:icon>
      <:content>
        {{! ── Licence Status ── }}
        <div class="sa-pcard sa-pcard--settings">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "lock"}}</span>Licence Status</h3>
            <p class="sa-pcard__desc">This forum's Sysaru licence status and
              activation. Unlocks the Admin Dashboard in the Sysaru mobile app.</p>

            {{#if this.hasLicenseKey}}
              <div class="sa-licensed__fade-in">
                <div class="sa-prow">
                  <div class="sa-prow__label">
                    <span class="sa-prow__title">Status</span>
                    <span class="sa-prow__desc">Whether this forum's licence is
                      currently active</span>
                  </div>
                  <div class="sa-prow__control">
                    <span
                      class="sa-licensed__status {{this.statusClass}}"
                    >{{this.statusLabel}}</span>
                  </div>
                </div>
              </div>

              {{#if this.stateMessage}}
                <div
                  class="sa-licensed__state-message sa-licensed__state-message--{{this.license.status}}"
                >
                  {{this.stateMessage}}
                </div>
              {{/if}}

              {{#if this.tierLabel}}
                <div class="sa-prow">
                  <div class="sa-prow__label">
                    <span class="sa-prow__title">Tier</span>
                    <span class="sa-prow__desc">Your licence plan</span>
                  </div>
                  <div class="sa-prow__control">
                    <span
                      class="sa-licensed__tier {{this.tierClass}}"
                    >{{this.tierLabel}}</span>
                  </div>
                </div>
              {{/if}}

              <div class="sa-prow">
                <div class="sa-prow__label">
                  <span class="sa-prow__title">Licence Key</span>
                  <span class="sa-prow__desc">Your activated licence key</span>
                </div>
                <div class="sa-prow__control">
                  <span
                    class="sa-licensed__key-display"
                  >{{this.license.license_key_masked}}</span>
                </div>
              </div>

              {{#if this.license.expires_at}}
                <div class="sa-prow">
                  <div class="sa-prow__label">
                    <span class="sa-prow__title">{{this.expiresLabel}}</span>
                    <span class="sa-prow__desc">{{this.expiresDesc}}</span>
                  </div>
                  <div class="sa-prow__control">
                    <span
                      class="sa-licensed__expiry"
                    >{{this.license.expires_at}}</span>
                  </div>
                </div>
              {{/if}}
            {{else if this.license}}
              <div class="sa-licensed__fade-in">
                <div class="sa-prow">
                  <div class="sa-prow__label">
                    <span class="sa-prow__title">Licence Key</span>
                    <span class="sa-prow__desc">Paste the licence key from your
                      account portal</span>
                  </div>
                  <div class="sa-prow__control">
                    <div class="sa-licensed__key-wrapper">
                      <input
                        type="text"
                        value={{this.licenseKey}}
                        {{on "input" this.updateLicenseKey}}
                        placeholder="e.g. a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6"
                        class="sa-pfield__input sa-licensed__key-input
                          {{if this.licenseError 'sa-licensed__key-input--error'}}"
                      />
                      {{#if this.licenseError}}
                        <span
                          class="sa-licensed__hint sa-licensed__hint--error"
                        >{{this.licenseError}}</span>
                      {{else}}
                        <span class="sa-licensed__hint">Enter your licence key and
                          click Activate, or click Check Licence to verify an
                          existing key.</span>
                      {{/if}}
                    </div>
                  </div>
                </div>
              </div>
            {{/if}}

            {{#if this.license}}
              <div class="sa-licensed__actions sa-licensed__fade-in">
                {{#if this.needsKeyInput}}
                  <button
                    type="button"
                    class="btn btn-primary btn-small"
                    disabled={{this.activating}}
                    {{on "click" this.activateLicense}}
                  >{{if this.activating "Activating…" "Activate Licence"}}</button>
                {{/if}}

                {{#if this.showCheckButton}}
                  <button
                    type="button"
                    class="btn btn-default btn-small"
                    disabled={{this.checking}}
                    {{on "click" this.checkLicense}}
                  >{{if this.checking "Checking…" "Check Licence"}}</button>
                {{/if}}

                {{#if this.hasLicenseKey}}
                  {{#if this.confirmingReset}}
                    <button
                      type="button"
                      class="btn btn-danger btn-small"
                      disabled={{this.resetting}}
                      {{on "click" this.resetLicense}}
                    >{{if this.resetting "Resetting…" "Confirm Reset"}}</button>
                    <button
                      type="button"
                      class="btn btn-default btn-small"
                      disabled={{this.resetting}}
                      {{on "click" this.cancelResetLicense}}
                    >Cancel</button>
                  {{else}}
                    <button
                      type="button"
                      class="btn btn-danger btn-small"
                      {{on "click" this.requestResetLicense}}
                    >Reset Licence</button>
                  {{/if}}
                {{/if}}
              </div>
            {{/if}}
          </div>
        </div>

        {{! ── Documentation ── }}
        <div class="sa-pcard sa-pcard--community">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "list"}}</span>Documentation</h3>
            <div class="sa-licensed__links">
              <a
                href={{this.readmeUrl}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>README</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
              <a
                href={{this.changelogUrl}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>Changelog</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
            </div>
          </div>
        </div>

        {{! ── Plugin Info ── }}
        <div class="sa-pcard sa-pcard--support">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "about"}}</span>Plugin Info</h3>
            <div class="sa-prow">
              <div class="sa-prow__label"><span class="sa-prow__title">Version</span></div>
              <div class="sa-prow__control"><span>{{APP_VERSION}}</span></div>
            </div>
            <div class="sa-prow">
              <div class="sa-prow__label"><span
                  class="sa-prow__title"
                >Identifier</span></div>
              <div class="sa-prow__control"><span>sysaru-app</span></div>
            </div>
            <div class="sa-prow">
              <div class="sa-prow__label"><span class="sa-prow__title">Safe Mode
                  URL</span></div>
              <div class="sa-prow__control"><code>{{this.safeModeUrl}}</code></div>
            </div>
          </div>
        </div>
      </:content>
    </SaPageLayout>
  </template>
}
