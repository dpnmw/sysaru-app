import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import formatDate from "discourse/helpers/format-date";
import { i18n } from "discourse-i18n";
import SaLicenseLock from "./sa-license-lock";
import SaPageLayout from "./sa-page-layout";

export default class SysaruNotifications extends Component {
  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.notifications.title"
      @descriptionLabel="sysaru_app.admin.notifications.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M518.33-501.33ZM480-80q-33 0-56.5-23.5T400-160h160q0 33-23.5 56.5T480-80ZM160-200v-66.67h80v-296q0-83.66 49.67-149.5Q339.33-778 420-796v-24q0-25 17.5-42.5T480-880q25 0 42.5 17.5T540-820v24q31 7 57.5 21.83 26.5 14.84 48.17 35.5l-48.34 49q-23-21-53.33-33.66Q513.67-736 480-736q-72 0-122.67 50.67-50.66 50.66-50.66 122.66v296H800V-200H160Z" />
        </svg>
      </:icon>
      <:content>

        {{! ── Push Delivery: managed licence or self hosted relay ── }}
        <div class="sa-card sa-card--features sa-push-activate">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">Push Delivery</h3>
            <p class="sa-card__description">
              Choose how this forum delivers push notifications.
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Delivery</span>
                  <span class="sa-row__desc">Managed uses Sysaru's push service with a license key. Self hosted uses a relay you run for your Branded App.</span>
                </div>
                <div class="sa-row__control" style="gap: 6px;">
                  <DButton
                    @translatedLabel="Managed"
                    @action={{fn @controller.setRelayMode "provisioned"}}
                    class={{if
                      @controller.usingCustomRelay
                      "btn-default btn-small"
                      "btn-primary btn-small"
                    }}
                  />
                  <DButton
                    @translatedLabel="Self Hosted"
                    @action={{fn @controller.setRelayMode "custom"}}
                    class={{if
                      @controller.usingCustomRelay
                      "btn-primary btn-small"
                      "btn-default btn-small"
                    }}
                  />
                </div>
              </div>
            </div>

            {{#if @controller.usingCustomRelay}}
              <p class="sa-card__description">
                For Branded Apps only. Your relay sends with your app's own Apple
                and Firebase keys, so it cannot deliver to the Sysaru app. Self
                hosted relays are not covered by support.
              </p>
              <div class="sa-fields">
                <div
                  class="sa-row"
                  style="flex-direction: column; align-items: stretch; gap: 8px;"
                >
                  <div class="sa-row__label">
                    <span class="sa-row__title">Relay URL</span>
                    <span class="sa-row__desc">
                      {{#if @controller.customRelayReady}}
                        A relay URL is saved and hidden. Enter a new one to replace it.
                      {{else}}
                        The base address of your relay. Notifications are sent to its /send path.
                      {{/if}}
                    </span>
                  </div>
                  <div class="sa-row__control" style="align-items: stretch;">
                    <input
                      type="text"
                      class="sa-input"
                      style="width: 100%;"
                      placeholder="https://push.example.com"
                      value={{@controller.customUrl}}
                      {{on "input" @controller.updateCustomUrl}}
                    />
                  </div>
                </div>

                <div
                  class="sa-row"
                  style="flex-direction: column; align-items: stretch; gap: 8px;"
                >
                  <div class="sa-row__label">
                    <span class="sa-row__title">Relay token</span>
                    <span class="sa-row__desc">
                      {{#if @controller.relayTokenSet}}
                        A token is saved and hidden. Enter a new one to replace it.
                      {{else}}
                        The bearer token your relay requires.
                      {{/if}}
                    </span>
                  </div>
                  <div class="sa-row__control" style="align-items: stretch; gap: 6px;">
                    <input
                      type="password"
                      class="sa-input"
                      style="width: 100%;"
                      placeholder={{@controller.relayTokenPlaceholder}}
                      value={{@controller.relayToken}}
                      {{on "input" @controller.updateRelayToken}}
                    />
                    {{#if @controller.relayTokenSet}}
                      <DButton
                        @translatedLabel="Clear token"
                        @icon="trash-can"
                        {{on "click" @controller.clearRelayToken}}
                        class="btn-default btn-small"
                      />
                    {{/if}}
                  </div>
                </div>
              </div>
              <div class="sa-cleanup-row" style="gap: 8px;">
                <DButton
                  @label="sysaru_app.admin.notifications.save_relay"
                  @icon="check"
                  {{on "click" @controller.saveRelay}}
                  class="btn-primary btn-small"
                />
                {{#if @controller.relaySettingsSaved}}
                  <DButton
                    @label="sysaru_app.admin.notifications.clear_relay_settings"
                    @icon="trash-can"
                    {{on "click" @controller.clearRelaySettings}}
                    class="btn-default btn-small"
                  />
                {{/if}}
              </div>
            {{else}}
              {{#unless @controller.pushActivated}}
                <div class="sa-fields">
                  <div
                    class="sa-row"
                    style="flex-direction: column; align-items: stretch; gap: 8px;"
                  >
                    <div class="sa-row__label">
                      <span class="sa-row__title">Push license key</span>
                      <span class="sa-row__desc">From your Sysaru push add-on purchase.</span>
                    </div>
                    <div class="sa-row__control" style="align-items: stretch;">
                      <input
                        type="text"
                        class="sa-input"
                        style="width: 100%;"
                        placeholder="Enter push license key"
                        value={{@controller.licenseKey}}
                        {{on "input" @controller.updateLicenseKey}}
                      />
                    </div>
                  </div>
                </div>
                <div class="sa-cleanup-row" style="gap: 8px;">
                  <a
                    class="btn btn-default btn-small"
                    href="https://sysaru.app/#owners"
                    target="_blank"
                    rel="noopener noreferrer"
                  >Get Push</a>
                  <DButton
                    @label="sysaru_app.admin.notifications.validate_activate"
                    @icon="unlock"
                    @disabled={{@controller.isActivating}}
                    {{on "click" @controller.activateRelay}}
                    class="btn-primary btn-small"
                  />
                </div>
              {{else}}
                <div class="sa-fields">
                  <div class="sa-row">
                    <div class="sa-row__label">
                      <span class="sa-row__title">✓ Push service active</span>
                      <span class="sa-row__desc">This forum is connected to Sysaru's push service. Notifications can be delivered to registered devices.</span>
                    </div>
                    <div class="sa-row__control">
                      <DButton
                        @label="sysaru_app.admin.notifications.clear_relay"
                        @icon="trash-can"
                        {{on "click" @controller.clearRelay}}
                        class="btn-small btn-danger"
                      />
                    </div>
                  </div>
                  {{#if @controller.pushStatus.license_key_masked}}
                    <div class="sa-row">
                      <div class="sa-row__label">
                        <span class="sa-row__title">License key</span>
                        <span class="sa-row__desc">The activated key for this forum.</span>
                      </div>
                      <div class="sa-row__control">
                        <span
                          style="font-family: monospace; opacity: 0.75;"
                        >{{@controller.pushStatus.license_key_masked}}</span>
                      </div>
                    </div>
                  {{/if}}
                  {{#if @controller.pushExpiresAt}}
                    <div class="sa-row">
                      <div class="sa-row__label">
                        <span class="sa-row__title">Expires</span>
                        <span class="sa-row__desc">When this forum's push add-on expires.</span>
                      </div>
                      <div class="sa-row__control">
                        <span
                          class="sa-licensed__expiry"
                        >{{@controller.pushExpiresAt}}</span>
                      </div>
                    </div>
                  {{/if}}
                </div>
              {{/unless}}
            {{/if}}
          </div>
        </div>

        {{! ── Relay pending: license active, managed relay not provisioned yet ── }}
        {{#if @controller.pendingProvisioning}}
          <div class="sa-card sa-card--features sa-pending-banner">
            <div class="sa-card__body">
              <h3 class="sa-card__heading">
                Push relay pending
                <span class="sa-pending-badge">Preparing</span>
              </h3>
              <p class="sa-card__description">
                Your push license is active. The managed relay for this forum is
                being prepared; delivery starts automatically as soon as it is
                assigned. This is checked every hour, or you can check now.
              </p>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Relay assignment</span>
                  <span class="sa-row__desc">No pushes are sent while the relay is pending.</span>
                </div>
                <div class="sa-row__control">
                  <DButton
                    @label="sysaru_app.admin.notifications.check_now"
                    @icon="arrows-rotate"
                    @isLoading={{@controller.isRechecking}}
                    {{on "click" @controller.recheckRelay}}
                    class="btn-primary btn-small"
                  />
                </div>
              </div>
            </div>
          </div>
        {{/if}}

        {{! ── Daily allowance, hourly snapshot from acmanager (managed only) ── }}
        {{#if @controller.showAllowance}}
          <div class="sa-card sa-card--features">
            <div class="sa-card__body">
              <h3 class="sa-card__heading">
                Daily Allowance
                {{#if @controller.quota.plan}}
                  <span class="sa-lock-badge">{{@controller.quota.plan}}</span>
                {{/if}}
              </h3>
              <p class="sa-card__description">
                How much of today's push allowance this forum has used. Refreshed
                hourly; the allowance resets daily.
              </p>

              {{#if @controller.pushPaused}}
                <p class="sa-quota__note sa-quota__note--alert">
                  Push is paused for this forum. Notifications are not being
                  delivered. Contact support to have it resumed.
                </p>
              {{/if}}

              {{#if @controller.quotaCapped}}
                <div class="sa-quota">
                  <div class="sa-quota__head">
                    <span class="sa-quota__count">{{@controller.quota.sends_today}}</span>
                    <span class="sa-quota__of">of {{@controller.quota.daily_limit}} today</span>
                    <span class="sa-quota__remaining">{{@controller.quota.remaining}} remaining</span>
                  </div>
                  <div class="sa-quota__bar">
                    <div
                      class="sa-quota__fill {{@controller.quotaBarClass}}"
                      style={{@controller.quotaBarStyle}}
                    ></div>
                  </div>
                  {{#if @controller.quotaExhausted}}
                    <p class="sa-quota__note sa-quota__note--alert">
                      You are over today's allowance. Upgrade your push plan for a
                      higher daily allowance.
                    </p>
                  {{else if @controller.quotaNearLimit}}
                    <p class="sa-quota__note sa-quota__note--warn">
                      You are close to today's allowance.
                    </p>
                  {{/if}}
                </div>
              {{else}}
                <div class="sa-quota">
                  <div class="sa-quota__head">
                    <span class="sa-quota__count">{{@controller.quota.sends_today}}</span>
                    <span class="sa-quota__of">sent today, no daily limit</span>
                  </div>
                </div>
              {{/if}}

              <div class="sa-fields">
                <div class="sa-row">
                  <div class="sa-row__label">
                    <span class="sa-row__title">Usage</span>
                    <span class="sa-row__desc">
                      {{@controller.quota.sends_30d}} sent over 30 days to
                      {{@controller.quota.devices_30d}} active devices.
                    </span>
                  </div>
                  <div class="sa-row__control">
                    <DButton
                      @label="sysaru_app.admin.notifications.refresh_usage"
                      @icon="arrows-rotate"
                      @isLoading={{@controller.isRefreshingQuota}}
                      {{on "click" @controller.refreshQuota}}
                      class="btn-small"
                    />
                  </div>
                </div>
              </div>
            </div>
          </div>
        {{/if}}

        {{! ── Push toggle, gated on delivery being set up ── }}
        <div class="sa-card sa-card--features">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              Push Notifications
              {{#unless @controller.pushAvailable}}
                <span class="sa-lock-badge">Setup Required</span>
              {{/unless}}
            </h3>
            <p class="sa-card__description">
              Enable or disable push notifications for the mobile app.{{#unless
                @controller.pushAvailable
              }}{{#if @controller.usingCustomRelay}} Save your relay URL above to turn this on.{{else}} Activate the push service above to turn this on.{{/if}}{{/unless}}
            </p>
            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Push Notifications Enabled</span>
                  <span class="sa-row__desc">When enabled, the app can send push notifications to registered devices.</span>
                </div>
                <div class="sa-row__control">
                  <label
                    class="sa-toggle
                      {{if @controller.pushLocked 'sa-toggle--disabled'}}"
                  >
                    <input
                      type="checkbox"
                      checked={{@controller.pushNotificationsEnabled}}
                      disabled={{@controller.pushLocked}}
                      {{on "change" @controller.togglePushNotifications}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                </div>
              </div>

            </div>
          </div>
        </div>

        {{! ── Registered Devices, locked until delivery is set up ── }}
        <div class="sa-card sa-card--community">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              Registered Devices
              {{#unless @controller.pushAvailable}}
                <span class="sa-lock-badge">Setup Required</span>
              {{/unless}}
            </h3>
            <div class="{{unless @controller.pushAvailable 'sa-locked-body'}}">
              <div class="sa-device-stats">
                <div class="sa-device-stat">
                  <div class="sa-device-stat__icon sa-device-stat__icon--total">
                    <svg viewBox="0 -960 960 960" width="24" height="24" fill="white"><path d="M280-40q-33 0-56.5-23.5T200-120v-720q0-33 23.5-56.5T280-920h400q33 0 56.5 23.5T760-840v720q0 33-23.5 56.5T680-40H280Zm0-120v40h400v-40H280Zm0-80h400v-480H280v480Zm0-560h400v-40H280v40Z"/></svg>
                  </div>
                  <span class="sa-device-stat__value">{{@controller.computedStats.total}}</span>
                  <span class="sa-device-stat__label">Total</span>
                </div>
                <div class="sa-device-stat">
                  <div class="sa-device-stat__icon sa-device-stat__icon--ios">
                    <svg viewBox="0 0 24 24" width="22" height="22" fill="white"><path d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"/></svg>
                  </div>
                  <span class="sa-device-stat__value">{{@controller.computedStats.ios}}</span>
                  <span class="sa-device-stat__label">iOS</span>
                </div>
                <div class="sa-device-stat">
                  <div class="sa-device-stat__icon sa-device-stat__icon--android">
                    <svg viewBox="0 0 24 24" width="22" height="22" fill="white"><path d="M17.6 11.48l1.74-3c.17-.3.07-.68-.22-.85-.3-.17-.68-.07-.85.22l-1.76 3.06c-1.33-.6-2.81-.95-4.41-.95s-3.09.35-4.42.95L5.87 7.85c-.17-.29-.55-.39-.85-.22-.29.17-.39.55-.22.85l1.74 3C3.69 13.21 1.72 16 1.5 19.5h21c-.22-3.5-2.19-6.29-4.9-8.02zM7 17.25c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1zm10 0c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1z"/></svg>
                  </div>
                  <span class="sa-device-stat__value">{{@controller.computedStats.android}}</span>
                  <span class="sa-device-stat__label">Android</span>
                </div>
                <div class="sa-device-stat">
                  <div class="sa-device-stat__icon sa-device-stat__icon--macos">
                    <svg viewBox="0 0 24 24" width="22" height="22" fill="white"><path d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"/></svg>
                  </div>
                  <span class="sa-device-stat__value">{{@controller.computedStats.macos}}</span>
                  <span class="sa-device-stat__label">macOS</span>
                </div>
              </div>
              <div class="sa-cleanup-row">
                <DButton
                  @label="sysaru_app.admin.notifications.run_cleanup"
                  @icon="trash-can"
                  {{on "click" @controller.runCleanup}}
                  class="btn-small btn-default"
                />
              </div>
              {{#unless @controller.pushAvailable}}
                <SaLicenseLock />
              {{/unless}}
            </div>
          </div>
        </div>

        {{! ── Find User Devices, locked until delivery is set up ── }}
        <div class="sa-card sa-card--community">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              Find User Devices
              {{#unless @controller.pushAvailable}}
                <span class="sa-lock-badge">Setup Required</span>
              {{/unless}}
            </h3>
            <p class="sa-card__description">Search by username to view and manage a user's registered devices.</p>
            <div class="{{unless @controller.pushAvailable 'sa-locked-body'}}">
              <div class="sa-search-row">
                <input
                  type="text"
                  class="sa-input"
                  placeholder={{i18n "sysaru_app.admin.notifications.search_placeholder"}}
                  value={{@controller.searchUsername}}
                  {{on "input" @controller.updateSearchUsername}}
                />
                <DButton
                  @label="sysaru_app.admin.notifications.search"
                  @icon="magnifying-glass"
                  {{on "click" @controller.searchDevices}}
                  class="btn-primary btn-small"
                />
              </div>

              {{#if @controller.isSearching}}
                <p class="sysaru-admin__empty">Searching...</p>
              {{else if @controller.hasSearched}}
                {{#if @controller.searchResults.length}}
                  <table class="d-admin-table sysaru-admin__table">
                    <thead>
                      <tr>
                        <th>{{i18n "sysaru_app.admin.notifications.user"}}</th>
                        <th>{{i18n "sysaru_app.admin.notifications.platform"}}</th>
                        <th>{{i18n "sysaru_app.admin.notifications.registered"}}</th>
                        <th></th>
                      </tr>
                    </thead>
                    <tbody>
                      {{#each @controller.searchResults as |sub|}}
                        <tr class="d-admin-row__content">
                          <td class="d-admin-row__overview">
                            <a href="/admin/users/{{sub.user_id}}/{{sub.username}}">
                              {{sub.username}}
                            </a>
                          </td>
                          <td class="d-admin-row__detail">{{sub.platform}}</td>
                          <td class="d-admin-row__detail">{{formatDate sub.created_at}}</td>
                          <td class="d-admin-row__controls">
                            <DButton
                              @label="sysaru_app.admin.notifications.test_push"
                              @icon="paper-plane"
                              {{on "click" (fn @controller.sendTestPush sub)}}
                              class="btn-small btn-default"
                            />
                            <DButton
                              @label="sysaru_app.admin.notifications.remove"
                              @icon="trash-can"
                              {{on "click" (fn @controller.removeSubscription sub)}}
                              class="btn-small btn-danger"
                            />
                          </td>
                        </tr>
                      {{/each}}
                    </tbody>
                  </table>
                {{else}}
                  <p class="sysaru-admin__empty">
                    {{i18n "sysaru_app.admin.notifications.no_devices_for_user"}}
                  </p>
                {{/if}}
              {{/if}}
              {{#unless @controller.pushAvailable}}
                <SaLicenseLock />
              {{/unless}}
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
