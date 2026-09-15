import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { htmlSafe } from "@ember/template";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import APP_VERSION from "./sa-version";
import SaPageLayout from "./sa-page-layout";

const PLUGIN_ID = "sysaru-app";
const SUPPORT_BASE = "/admin/plugins/sysaru-app/support";
const REPO = "https://github.com/dpnmw/sysaru-app";
const PAID_SUPPORT_URL =
  "https://portal.dpnmediaworks.com/products/plugin/sysaru-plugin-support";
const SUPPORT_TICKET_URL = "https://portal.dpnmediaworks.com/account/tickets";

// Docker Manager's endpoints, the same ones its Update page reads. Absent
// (a non Docker install, or the plugin removed) they 404 and the card falls
// back to a plain link.
const DOCKER_REPOS = "/admin/docker/repos";
const DOCKER_LATEST = "/admin/docker/latest";
const UPDATE_PAGE = "/admin/update";

const ICONS = {
  repo:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="16 18 22 12 16 6"/><polyline points="8 6 2 12 8 18"/></svg>',
  cart:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="9" cy="21" r="1"/><circle cx="20" cy="21" r="1"/><path d="M1 1h4l2.68 13.39a2 2 0 0 0 2 1.61h9.72a2 2 0 0 0 2-1.61L23 6H6"/></svg>',
  github:
    '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 .5C5.65.5.5 5.65.5 12c0 5.08 3.29 9.39 7.86 10.91.58.1.79-.25.79-.56v-2.17c-3.2.7-3.87-1.37-3.87-1.37-.52-1.33-1.28-1.68-1.28-1.68-1.04-.71.08-.7.08-.7 1.15.08 1.76 1.18 1.76 1.18 1.03 1.76 2.7 1.25 3.35.96.1-.75.4-1.25.73-1.54-2.55-.29-5.24-1.28-5.24-5.68 0-1.26.45-2.28 1.18-3.09-.12-.29-.51-1.46.11-3.04 0 0 .97-.31 3.17 1.18a11 11 0 0 1 5.77 0c2.2-1.49 3.17-1.18 3.17-1.18.62 1.58.23 2.75.11 3.04.74.81 1.18 1.83 1.18 3.09 0 4.41-2.69 5.38-5.25 5.67.41.36.78 1.05.78 2.12v3.14c0 .31.21.67.8.56A11.51 11.51 0 0 0 23.5 12C23.5 5.65 18.35.5 12 .5z"/></svg>',
  ticket:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 9V7a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-2a2 2 0 0 0 0-4Z"/><line x1="13" y1="5" x2="13" y2="19"/></svg>',
  update:
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="23 4 23 10 17 10"/><path d="M20.49 15a9 9 0 1 1-2.12-9.36L23 10"/></svg>',
};

function iconHtml(name) {
  return htmlSafe(ICONS[name] || "");
}

export default class SysaruSupport extends Component {
  @tracked telemetryEnabled = true;
  @tracked version = APP_VERSION;

  // Update check state: "checking", "current", "behind", "unavailable".
  @tracked updateState = "checking";
  @tracked commitsBehind = null;
  @tracked repoId = null;

  constructor() {
    super(...arguments);
    this.loadStatus();
    this.checkForUpdates();
  }

  async loadStatus() {
    try {
      const status = await ajax(`${SUPPORT_BASE}/status.json`);
      this.telemetryEnabled = status.telemetry_enabled ?? true;
      this.version = status.version || APP_VERSION;
    } catch {
      // best-effort; the tab renders with its defaults
    }
  }

  // Mirrors Docker Manager's Update page: list repos, find ours, ask for its
  // latest remote commit, compare. Every field is guarded because the shape
  // is Docker Manager's to change.
  async checkForUpdates() {
    try {
      const data = await ajax(`${DOCKER_REPOS}.json`);
      const repos = data?.repos || [];
      const repo = repos.find(
        (r) =>
          r?.name === PLUGIN_ID ||
          r?.path?.split("/").pop() === PLUGIN_ID ||
          (r?.url || "").includes(`dpnmw/${PLUGIN_ID}`),
      );
      if (!repo) {
        this.updateState = "unavailable";
        return;
      }
      this.repoId = repo.id ?? null;

      const latest = await ajax(`${DOCKER_LATEST}.json`, {
        data: { path: repo.path },
      });
      const remote = latest?.latest;
      if (!remote?.version || !repo.version) {
        this.updateState = "unavailable";
        return;
      }
      if (remote.version === repo.version) {
        this.updateState = "current";
      } else {
        this.updateState = "behind";
        const behind = Number(remote.commits_behind);
        this.commitsBehind = Number.isFinite(behind) && behind > 0 ? behind : null;
      }
    } catch {
      this.updateState = "unavailable";
    }
  }

  get updateLabel() {
    switch (this.updateState) {
      case "checking":
        return "Checking…";
      case "current":
        return "Up to date";
      case "behind":
        return this.commitsBehind
          ? `${this.commitsBehind} ${this.commitsBehind === 1 ? "commit" : "commits"} behind`
          : "Update available";
      default:
        return "Unavailable";
    }
  }

  get updateBadgeClass() {
    if (this.updateState === "current") {
      return "sa-auth-badge sa-auth-badge--on";
    }
    if (this.updateState === "behind") {
      return "sa-auth-badge sa-auth-badge--off";
    }
    return "sa-support__muted";
  }

  get updateUnavailable() {
    return this.updateState === "unavailable";
  }

  get updatePageUrl() {
    return this.repoId ? `${UPDATE_PAGE}/${this.repoId}` : UPDATE_PAGE;
  }

  get readmeUrl() {
    return `${REPO}#readme`;
  }

  get releasesUrl() {
    return `${REPO}/releases`;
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

        {{! ── Plugin Support ── }}
        <div class="sa-pcard sa-pcard--support">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "ticket"}}</span>Plugin Support</h3>
            <p class="sa-pcard__desc">The plugin is free and open source, and bugs in it are fixed at no charge. Before opening a ticket, try Safe Mode
              and check the error log: this plugin's lines start with
              <code>[SysaruApp]</code>.</p>
            <div class="sa-licensed__links">
              <a href="/safe-mode" class="sa-licensed__link">
                <span>Check in Safe Mode First</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
              <a href="/logs" class="sa-licensed__link">
                <span>View Error Logs</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
            </div>
          </div>
        </div>

        {{! ── Paid Support ── }}
        <div class="sa-pcard sa-pcard--settings">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "cart"}}</span>Paid Support</h3>
            <p class="sa-pcard__desc">A one time charge for work on your own
              forum: setup, migrations, custom changes and upgrade help.</p>
            <div class="sa-licensed__links">
              <a
                href={{PAID_SUPPORT_URL}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>Purchase Paid Support</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
              <a
                href={{SUPPORT_TICKET_URL}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>Open a Support Ticket</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
            </div>
          </div>
        </div>

        {{! ── Plugin Repository ── }}
        <div class="sa-pcard sa-pcard--community">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "repo"}}</span>Plugin Repository</h3>
            <div class="sa-licensed__links">
              <a
                href={{REPO}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>View Plugin Repository</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
              <a
                href={{this.readmeUrl}}
                target="_blank"
                rel="noopener noreferrer"
                class="sa-licensed__link"
              >
                <span>Read the README</span>
                <span class="sa-licensed__arrow">&rarr;</span>
              </a>
            </div>
          </div>
        </div>

        {{! ── Updates ── }}
        <div class="sa-pcard sa-pcard--support">
          <div class="sa-pcard__body">
            <h3 class="sa-pcard__heading"><span
                class="sa-pcard__heading-icon"
              >{{iconHtml "update"}}</span>Plugin Updates</h3>
            <div class="sa-prow">
              <div class="sa-prow__label"><span class="sa-prow__title">Installed
                  Version</span></div>
              <div class="sa-prow__control"><span>{{this.version}}</span></div>
            </div>
            <div class="sa-prow">
              <div class="sa-prow__label">
                <span class="sa-prow__title">Update Status</span>
                {{#if this.updateUnavailable}}
                  <span class="sa-prow__desc">Checked through Docker Manager,
                    which is not available on this install.</span>
                {{/if}}
              </div>
              <div class="sa-prow__control">
                <span class={{this.updateBadgeClass}}>{{this.updateLabel}}</span>
              </div>
            </div>
            <div class="sa-prow">
              <div class="sa-prow__label">
                <span class="sa-prow__title">Send Anonymous Install Data</span>
                <span class="sa-prow__desc">Weekly, shares your site URL, plugin
                  and Discourse versions, whether push is active, and your total
                  and 30 day active member counts with DPN Media Works. Counts
                  only, no member identities.</span>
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
            <div class="sa-licensed__links sa-support__links-gap">
              {{#if this.updateUnavailable}}
                <a
                  href={{this.releasesUrl}}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="sa-licensed__link"
                >
                  <span>View Releases</span>
                  <span class="sa-licensed__arrow">&rarr;</span>
                </a>
              {{else}}
                <a href={{this.updatePageUrl}} class="sa-licensed__link">
                  <span>Open Update Page</span>
                  <span class="sa-licensed__arrow">&rarr;</span>
                </a>
              {{/if}}
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
