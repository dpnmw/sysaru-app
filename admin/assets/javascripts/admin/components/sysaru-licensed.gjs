import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import { service } from "@ember/service";
import { htmlSafe } from "@ember/template";
import { ajax } from "discourse/lib/ajax";
import SaPageLayout from "./sa-page-layout";
import APP_VERSION from "./sa-version";

const BASE = "/admin/plugins/sysaru-app/license";

const ICONS = {
  lock: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0110 0v4"/></svg>',
  shield:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>',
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

  get isLicensed() {
    return this.license?.active === true;
  }

  get hasLicenseKey() {
    return !!this.license?.license_key_masked;
  }

  get needsKeyInput() {
    return this.license && !this.hasLicenseKey;
  }

  get showPromoBlock() {
    return this.needsKeyInput;
  }

  get buyUrl() {
    return "https://portal.dpnmediaworks.com/pay/discourse/sysaru-app";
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

        {{#if this.showPromoBlock}}
          <div class="sa-page__licensing">
            <div class="sa-page__licensing-glow"></div>
            <div class="sa-page__licensing-content">
              <div class="sa-page__licensing-header">
                <span class="sa-page__licensing-badge">Sysaru Licence</span>
                <h2 class="sa-page__licensing-title">Pro for Your Whole Team.</h2>
                <p class="sa-page__licensing-subtitle">Licence this forum to
                  unlock Team Access — issue seat codes that give your staff and
                  members the full Sysaru Pro experience in the app, no app-store
                  subscription needed.</p>
              </div>

              <div class="sa-page__licensing-cards">
                <div class="sa-page__licensing-card">
                  <div
                    class="sa-page__licensing-card-icon sa-page__licensing-card-icon--ios"
                  >
                    <svg viewBox="0 0 24 24" width="28" height="28" fill="white"><path
                        d="M16 11c1.66 0 2.99-1.34 2.99-3S17.66 5 16 5s-3 1.34-3 3 1.34 3 3 3zm-8 0c1.66 0 2.99-1.34 2.99-3S9.66 5 8 5 5 6.34 5 8s1.34 3 3 3zm0 2c-2.33 0-7 1.17-7 3.5V19h14v-2.5c0-2.33-4.67-3.5-7-3.5zm8 0c-.29 0-.62.02-.97.05 1.16.84 1.97 1.97 1.97 3.45V19h6v-2.5c0-2.33-4.67-3.5-7-3.5z"
                      /></svg>
                  </div>
                  <span class="sa-page__licensing-card-label">Team Access</span>
                  <span class="sa-page__licensing-card-detail">Seat codes for
                    your community</span>
                </div>
                <div class="sa-page__licensing-card-plus">+</div>
                <div class="sa-page__licensing-card">
                  <div
                    class="sa-page__licensing-card-icon sa-page__licensing-card-icon--android"
                  >
                    <svg viewBox="0 0 24 24" width="28" height="28" fill="white"><path
                        d="M12 17.27L18.18 21l-1.64-7.03L22 9.24l-7.19-.61L12 2 9.19 8.63 2 9.24l5.46 4.73L5.82 21z"
                      /></svg>
                  </div>
                  <span class="sa-page__licensing-card-label">Sysaru Pro</span>
                  <span class="sa-page__licensing-card-detail">Unlocked for
                    every seat</span>
                </div>
              </div>

              <div class="sa-page__licensing-price">
                <span class="sa-page__licensing-original">$495</span>
                <div class="sa-page__licensing-sale">
                  <span class="sa-page__licensing-currency">$</span>
                  <span class="sa-page__licensing-amount">250</span>
                  <span class="sa-page__licensing-period">/year</span>
                </div>
                <span class="sa-page__licensing-save">Save 50%</span>
              </div>

              <ul class="sa-page__licensing-features">
                <li>5 team seats with per-member access codes</li>
                <li>Members unlock Pro — $99/year each in app stores</li>
                <li>3 devices per seat, revoke codes anytime</li>
                <li>Manage seats from this admin panel</li>
                <li>Full admin moderation controls</li>
                <li>Early access via a private update channel</li>
                <li>Exclusive team badge in the app</li>
                <li>Pin Favorites — fast forum switching</li>
                <li>Media Library — re-use any past upload</li>
                <li>Post Insights — reach &amp; engagement breakdowns</li>
                <li>Story Mode — trending topics carousel</li>
                <li>Post Mode — Quick Reply or Social Replies</li>
                <li>Tablet Mode — three-column layout</li>
              </ul>

              <a
                href={{this.buyUrl}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-page__licensing-cta"
              >
                Get Your Licence
              </a>
              <p class="sa-page__licensing-note">Annual subscription — 5 seats
                included. Billed via the DPN Media Works portal. Cancel
                anytime.</p>
            </div>
          </div>
        {{/if}}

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
