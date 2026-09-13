import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { htmlSafe } from "@ember/template";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import APP_VERSION from "./sa-version";
import SaPageLayout from "./sa-page-layout";

const SUPPORT_BASE = "/admin/plugins/sysaru-app/support";

const REPO = "https://github.com/dpnmw/sysaru-app";
const SUPPORT_PORTAL = "https://portal.dpnmediaworks.com/support";

const ICONS = {
  list: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="8" y1="6" x2="21" y2="6"/><line x1="8" y1="12" x2="21" y2="12"/><line x1="8" y1="18" x2="21" y2="18"/><line x1="3" y1="6" x2="3.01" y2="6"/><line x1="3" y1="12" x2="3.01" y2="12"/><line x1="3" y1="18" x2="3.01" y2="18"/></svg>',
  about:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="10"/><line x1="12" y1="16" x2="12" y2="12"/><line x1="12" y1="8" x2="12.01" y2="8"/></svg>',
  ticket:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 9V7a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-2a2 2 0 0 0 0-4Z"/><line x1="13" y1="5" x2="13" y2="19"/></svg>',
};

function iconHtml(name) {
  return htmlSafe(ICONS[name] || "");
}

// The plugin is free and public. Bugs are fixed for free through GitHub
// issues; paid support is one time work on a forum's own setup. This tab
// says so plainly, so the free tier never reads as bait.
export default class SysaruSupport extends Component {
  @tracked telemetryEnabled = true;
  @tracked version = APP_VERSION;
  @tracked latestVersion = null;
  @tracked loaded = false;

  constructor() {
    super(...arguments);
    this.loadStatus();
  }

  async loadStatus() {
    try {
      const status = await ajax(`${SUPPORT_BASE}/status.json`);
      this.telemetryEnabled = status.telemetry_enabled ?? true;
      this.version = status.version || APP_VERSION;
      this.latestVersion = status.latest_version || null;
    } catch {
      // status fetch is best-effort; the tab renders with its defaults
    } finally {
      this.loaded = true;
    }
  }

  @action
  async toggleTelemetry() {
    const newValue = !this.telemetryEnabled;
    try {
      await ajax(`${SUPPORT_BASE}/telemetry.json`, {
        type: "PUT",
        data: { telemetry_enabled: newValue },
      });
      this.telemetryEnabled = newValue;
    } catch (e) {
      popupAjaxError(e);
    }
  }

  get updateAvailable() {
    return (
      this.latestVersion !== null &&
      this.version !== "unknown" &&
      this.latestVersion !== this.version
    );
  }

  get latestLabel() {
    if (!this.loaded) {
      return "Checking…";
    }
    return this.latestVersion ?? "Unavailable";
  }

  get safeModeUrl() {
    return `${window.location.origin}/?safe_mode=no_plugins`;
  }

  get readmeUrl() {
    return REPO;
  }

  get issuesUrl() {
    return `${REPO}/issues`;
  }

  get changelogUrl() {
    return `${REPO}/releases`;
  }

  get supportPortalUrl() {
    return SUPPORT_PORTAL;
  }

  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.support.title"
      @descriptionLabel="sysaru_app.admin.support.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M478-240q21 0 35.5-14.5T528-290q0-21-14.5-35.5T478-340q-21 0-35.5 14.5T428-290q0 21 14.5 35.5T478-240Zm-36-154h74q0-33 7.5-52t42.5-52q26-26 41-49.5t15-56.5q0-56-41-86t-97-30q-57 0-92.5 30T342-618l66 26q5-18 22.5-39t53.5-21q32 0 48 17.5t16 38.5q0 20-12 37.5T506-526q-44 39-54 59t-10 73Zm38 314q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Z" />
        </svg>
      </:icon>
      <:content>

        {{! ── Get Help ── }}
        <div class="sa-pcard sa-pcard--support">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "ticket"}}</span>Get Help</h3>
            <p class="sa-pcard__desc">The Sysaru app plugin is free and open
              source. Bugs in the plugin are fixed at no charge through GitHub
              issues. Paid support is a one time charge for work on your own
              forum: setup, migrations, custom changes and upgrade help. Push
              notifications and Team Access are separate services with their
              own tabs.</p>
            <div class="sa-licensed__links">
              <a
                href={{this.issuesUrl}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>Report a Bug on GitHub</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
              <a
                href={{this.supportPortalUrl}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>Request Paid Support</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
            </div>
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
                <span>Releases and Changelog</span>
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
              <div class="sa-prow__label"><span class="sa-prow__title">Installed
                  Version</span></div>
              <div class="sa-prow__control"><span>{{this.version}}</span></div>
            </div>
            <div class="sa-prow">
              <div class="sa-prow__label">
                <span class="sa-prow__title">Latest Release</span>
                {{#if this.updateAvailable}}
                  <span class="sa-prow__desc">An update is available. Pull the
                    latest release and rebuild to get it.</span>
                {{/if}}
              </div>
              <div class="sa-prow__control">
                {{#if this.updateAvailable}}
                  <span class="sa-auth-badge sa-auth-badge--off">{{this.latestLabel}}</span>
                {{else}}
                  <span>{{this.latestLabel}}</span>
                {{/if}}
              </div>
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
            <div class="sa-prow">
              <div class="sa-prow__label">
                <span class="sa-prow__title">Send Anonymous Install Data</span>
                <span class="sa-prow__desc">Shares your site URL, plugin version
                  and whether push is active with DPN Media Works. No user data
                  is collected.</span>
              </div>
              <div class="sa-prow__control">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{this.telemetryEnabled}}
                    {{on "change" this.toggleTelemetry}}
                  />
                  <span class="sa-toggle__track"></span>
                </label>
              </div>
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
