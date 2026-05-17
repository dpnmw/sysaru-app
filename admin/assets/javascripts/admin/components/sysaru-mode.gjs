import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import SaPageLayout from "./sa-page-layout";

// Mode tab — the lead operational decision for a forum running the Sysaru
// app. Two cards:
//
//   1. Mode (Dynamic vs Static): controls whether the app fetches admin
//      changes from this plugin or renders from its build-time defaults.
//   2. Clear device caches: rotates a token that triggers a one-shot local
//      cache wipe on every install the next time it polls /state.
//
// Copy is deliberately verbose — admins land here first, this is where
// they form their mental model of how the plugin talks to their app.
export default class SysaruMode extends Component {
  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.mode.title"
      @descriptionLabel="sysaru_app.admin.mode.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M480-80q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Zm-40-82v-78q-33 0-56.5-23.5T360-320v-40L168-552q-3 18-5.5 36t-2.5 36q0 121 79.5 212T440-162Zm276-102q20-22 36-47.5t26.5-53q10.5-27.5 16-56.5t5.5-59q0-98-54.5-179T600-776v16q0 33-23.5 56.5T520-680h-80v80q0 17-11.5 28.5T400-560h-80v80h240q17 0 28.5 11.5T600-440v120h40q26 0 47 15.5t29 40.5Z"/>
        </svg>
      </:icon>

      <:content>

      {{! ── Card 1: Mode ── }}
      <div class="sa-card sa-card--mode">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">
            <span class="sa-card__heading-icon">
              <svg viewBox="0 -960 960 960"><path d="M480-160q-134 0-227-93t-93-227q0-134 93-227t227-93q69 0 132 28.5T720-690v-110h80v280H520v-80h168q-32-56-87.5-88T480-720q-100 0-170 70t-70 170q0 100 70 170t170 70q77 0 139-44t87-116h84q-28 106-114 173t-196 67Z"/></svg>
            </span>
            Plugin Connection Mode
          </h3>
          <p class="sa-card__description">
            Decide whether the mobile app fetches admin-managed configuration from this plugin
            on launch (Dynamic), or ignores plugin updates entirely and renders from its
            build-time defaults baked into <code>brand.json</code> (Static).
            <strong>The goal of Static is to optimize speed and reduce API calls</strong> for
            white-label deployments where the app is shipped once and rarely changes.
          </p>

          <div class="sa-mode-options">

            {{! Dynamic option }}
            <button
              type="button"
              class="sa-mode-option {{if @controller.isDynamic 'sa-mode-option--selected'}}"
              {{on "click" @controller.setDynamic}}
            >
              <div class="sa-mode-option__header">
                <span class="sa-mode-option__radio">
                  {{#if @controller.isDynamic}}
                    <span class="sa-mode-option__radio-dot"></span>
                  {{/if}}
                </span>
                <span class="sa-mode-option__title">Dynamic</span>
                <span class="sa-mode-option__badge sa-mode-option__badge--default">Default</span>
              </div>
              <p class="sa-mode-option__desc">
                The app fetches admin changes from this plugin on launch and re-checks every
                30 minutes. Recommended if you want to update branding, drawer items, feature
                flags, or video upload settings without rebuilding the app.
              </p>
              <ul class="sa-mode-option__points">
                <li>Admin changes propagate within 30 minutes of the next app launch.</li>
                <li>App makes 1 cold-launch fetch + periodic refresh per session.</li>
                <li>Best for active white-label customers iterating on app config.</li>
              </ul>
            </button>

            {{! Static option }}
            <button
              type="button"
              class="sa-mode-option {{if @controller.isStatic 'sa-mode-option--selected'}}"
              {{on "click" @controller.setStatic}}
            >
              <div class="sa-mode-option__header">
                <span class="sa-mode-option__radio">
                  {{#if @controller.isStatic}}
                    <span class="sa-mode-option__radio-dot"></span>
                  {{/if}}
                </span>
                <span class="sa-mode-option__title">Static</span>
                <span class="sa-mode-option__badge sa-mode-option__badge--perf">Fewer API calls</span>
              </div>
              <p class="sa-mode-option__desc">
                The app skips this plugin entirely for branding, drawer, onboarding, and
                feature flags — it reads everything from its build-time <code>brand.json</code>.
                Recommended for white-label deployments where the app is built once with fixed
                branding and never needs admin tweaks.
              </p>
              <ul class="sa-mode-option__points">
                <li>Zero plugin fetches except a cheap once-per-day mode/cache check.</li>
                <li>Faster cold-launch — no waiting on a plugin response to render.</li>
                <li>Admin edits in Branding/Features/Drawer tabs will <strong>not</strong> reach the app.</li>
              </ul>
            </button>

          </div>

          <div class="sa-mode-footer-note">
            <svg viewBox="0 -960 960 960" width="16" height="16"><path d="M440-280h80v-240h-80v240Zm40-320q17 0 28.5-11.5T520-640q0-17-11.5-28.5T480-680q-17 0-28.5 11.5T440-640q0 17 11.5 28.5T480-600Zm0 520q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Z"/></svg>
            <span>License verification still runs on a 24h schedule in both modes — Static does not affect license enforcement.</span>
          </div>
        </div>
      </div>

      {{! ── Card 2: Clear Device Caches ── }}
      <div class="sa-card sa-card--mode">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">
            <span class="sa-card__heading-icon">
              <svg viewBox="0 -960 960 960"><path d="m480-336 144-144-51-51-57 57v-150h-72v150l-57-57-51 51 144 144ZM263-144q-29.7 0-50.85-21.15Q191-186.3 191-216v-528h-47v-72h192v-48h288v48h192v72h-47v528q0 30-21.15 51.15Q726.7-144 697-144H263Zm434-600H263v528h434v-528ZM263-744v528-528Z"/></svg>
            </span>
            Clear Device Caches
          </h3>
          <p class="sa-card__description">
            Force every installed app to wipe its locally-cached brand config, license,
            top contributors, pending posts, and other plugin-derived state on its next
            daily check-in. Useful when you flip from Dynamic to Static and want every
            device to drop stale plugin data and fall back to <code>brand.json</code>
            cleanly, or when you've made admin changes you want users to see immediately
            on next launch.
          </p>

          <div class="sa-mode-cache-action">
            <button
              type="button"
              class="sa-button sa-button--danger"
              disabled={{@controller._isClearing}}
              {{on "click" @controller.clearAllDeviceCaches}}
            >
              {{#if @controller._isClearing}}
                Sending…
              {{else}}
                Send Clear Cache to All Devices
              {{/if}}
            </button>
            {{#if @controller.hasClearCacheBeenIssued}}
              <span class="sa-mode-cache-action__hint">
                A clear-cache request is currently active. Devices will pick it up within 24 hours.
              </span>
            {{/if}}
          </div>

          <div class="sa-mode-footer-note">
            <svg viewBox="0 -960 960 960" width="16" height="16"><path d="M440-280h80v-240h-80v240Zm40-320q17 0 28.5-11.5T520-640q0-17-11.5-28.5T480-680q-17 0-28.5 11.5T440-640q0 17 11.5 28.5T480-600Zm0 520q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Z"/></svg>
            <span>Apps check for this trigger once per 24 hours along with the mode check, so propagation can take up to a day.</span>
          </div>
        </div>
      </div>

      </:content>
    </SaPageLayout>
  </template>
}
