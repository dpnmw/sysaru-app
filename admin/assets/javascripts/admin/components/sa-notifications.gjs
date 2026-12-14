import { concat, fn } from "@ember/helper";
import { on } from "@ember/modifier";
import getURL from "discourse/lib/get-url";
import DButton from "discourse/ui-kit/d-button";
import dFormatDate from "discourse/ui-kit/helpers/d-format-date";
import { i18n } from "discourse-i18n";
import SaLicenseLock from "./sa-license-lock";
import SaPageLayout from "./sa-page-layout";

export default <template>
  <SaPageLayout
    @titleLabel="sysaru_app.admin.notifications.title"
    @descriptionLabel="sysaru_app.admin.notifications.description"
  >
    <:icon>
      <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
        <path
          d="M160-200v-66.67h80v-296q0-83.66 49.67-149.5Q339.33-778 420-796v-24q0-25 17.5-42.5T480-880q25 0 42.5 17.5T540-820v24q80.67 18 130.33 83.83Q720-646.33 720-562.67v296h80V-200H160Zm320 120q-33 0-56.5-23.5T400-160h160q0 33-23.5 56.5T480-80Z"
        />
      </svg>
    </:icon>
    <:content>

      {{! ── Push Setup: managed licence or self hosted relay ── }}
      <div class="sa-card sa-card--features sa-push-activate">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">{{i18n
              "sysaru_app.admin.notifications.setup.title"
            }}</h3>
          <p class="sa-card__description">
            {{i18n "sysaru_app.admin.notifications.setup.description"}}
          </p>

          <div class="sa-fields sa-push-mode">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.notifications.setup.service_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.notifications.setup.service_description"
                  }}</span>
              </div>
              <div
                class="sa-row__control sa-row__control--auto"
                style="gap: 6px;"
              >
                <DButton
                  @label="sysaru_app.admin.notifications.setup.mode_managed"
                  @action={{fn @controller.setRelayMode "provisioned"}}
                  class={{if
                    @controller.usingCustomRelay
                    "btn-default btn-small"
                    "btn-primary btn-small"
                  }}
                />
                <DButton
                  @label="sysaru_app.admin.notifications.setup.mode_self_hosted"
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
            <div class="sa-fields">
              <div
                class="sa-row"
                style="flex-direction: column; align-items: stretch; gap: 8px;"
              >
                <div class="sa-row__label">
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.notifications.setup.relay_url_title"
                    }}</span>
                  <span class="sa-row__desc">
                    {{#if @controller.customRelayReady}}
                      {{i18n
                        "sysaru_app.admin.notifications.setup.relay_url_saved"
                      }}
                    {{else}}
                      {{i18n
                        "sysaru_app.admin.notifications.setup.relay_url_description"
                      }}
                    {{/if}}
                  </span>
                </div>
                <div class="sa-row__control" style="align-items: stretch;">
                  <input
                    type="text"
                    class="sa-input"
                    style="width: 100%;"
                    placeholder={{i18n
                      "sysaru_app.admin.notifications.setup.relay_url_placeholder"
                    }}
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
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.notifications.setup.relay_token_title"
                    }}</span>
                  <span class="sa-row__desc">
                    {{#if @controller.relayTokenSet}}
                      {{i18n
                        "sysaru_app.admin.notifications.setup.relay_token_saved"
                      }}
                    {{else}}
                      {{i18n
                        "sysaru_app.admin.notifications.setup.relay_token_description"
                      }}
                    {{/if}}
                  </span>
                </div>
                <div
                  class="sa-row__control"
                  style="align-items: stretch; gap: 6px;"
                >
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
                      @label="sysaru_app.admin.notifications.setup.clear_token_button"
                      @icon="trash-can"
                      @disabled={{@controller.isSavingRelay}}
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
                @disabled={{@controller.isSavingRelay}}
                {{on "click" @controller.saveRelay}}
                class="btn-primary btn-small"
              />
              {{#if @controller.relaySettingsSaved}}
                <DButton
                  @label="sysaru_app.admin.notifications.clear_relay_settings"
                  @icon="trash-can"
                  @disabled={{@controller.isSavingRelay}}
                  {{on "click" @controller.clearRelaySettings}}
                  class="btn-default btn-small"
                />
              {{/if}}
            </div>
          {{else}}
            {{#if @controller.pushActivated}}
              <div class="sa-fields">
                <div class="sa-row">
                  <div class="sa-row__label">
                    <span class="sa-row__title">✓
                      {{i18n
                        "sysaru_app.admin.notifications.setup.active_title"
                      }}</span>
                    <span class="sa-row__desc">{{i18n
                        "sysaru_app.admin.notifications.setup.active_description"
                      }}</span>
                  </div>
                  <div class="sa-row__control">
                    <DButton
                      @label="sysaru_app.admin.notifications.clear_relay"
                      @icon="trash-can"
                      @disabled={{@controller.isSavingRelay}}
                      {{on "click" @controller.clearRelay}}
                      class="btn-small btn-danger"
                    />
                  </div>
                </div>
                {{#if @controller.pushStatus.license_key_masked}}
                  <div class="sa-row">
                    <div class="sa-row__label">
                      <span class="sa-row__title">{{i18n
                          "sysaru_app.admin.notifications.setup.license_key_label"
                        }}</span>
                      <span class="sa-row__desc">{{i18n
                          "sysaru_app.admin.notifications.setup.license_key_active_description"
                        }}</span>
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
                      <span class="sa-row__title">{{i18n
                          "sysaru_app.admin.notifications.setup.expires_title"
                        }}</span>
                      <span class="sa-row__desc">{{i18n
                          "sysaru_app.admin.notifications.setup.expires_description"
                        }}</span>
                    </div>
                    <div class="sa-row__control">
                      <span
                        class="sa-links__expiry"
                      >{{@controller.pushExpiresLabel}}</span>
                    </div>
                  </div>
                {{/if}}
              </div>
            {{else}}
              <div class="sa-fields">
                <div
                  class="sa-row"
                  style="flex-direction: column; align-items: stretch; gap: 8px;"
                >
                  <div class="sa-row__label">
                    <span class="sa-row__title">{{i18n
                        "sysaru_app.admin.notifications.setup.license_key_title"
                      }}</span>
                    <span class="sa-row__desc">{{i18n
                        "sysaru_app.admin.notifications.setup.license_key_description"
                      }}</span>
                  </div>
                  <div class="sa-row__control" style="align-items: stretch;">
                    <input
                      type="text"
                      class="sa-input"
                      style="width: 100%;"
                      placeholder={{i18n
                        "sysaru_app.admin.notifications.setup.license_key_placeholder"
                      }}
                      value={{@controller.licenseKey}}
                      {{on "input" @controller.updateLicenseKey}}
                    />
                  </div>
                </div>
              </div>
              <div class="sa-cleanup-row" style="gap: 8px;">
                <a
                  class="btn btn-default btn-small"
                  href="https://sysaru.com/#owners"
                  target="_blank"
                  rel="noopener noreferrer"
                >{{i18n "sysaru_app.admin.notifications.setup.get_push"}}</a>
                <DButton
                  @label="sysaru_app.admin.notifications.validate_activate"
                  @icon="unlock"
                  @disabled={{@controller.isActivating}}
                  {{on "click" @controller.activateRelay}}
                  class="btn-primary btn-small"
                />
              </div>
            {{/if}}
          {{/if}}
        </div>
      </div>

      {{! ── Relay pending: license active, managed relay not provisioned yet ── }}
      {{#if @controller.pendingProvisioning}}
        <div class="sa-card sa-card--features sa-pending-banner">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              {{i18n "sysaru_app.admin.notifications.pending.title"}}
              <span class="sa-pending-badge">{{i18n
                  "sysaru_app.admin.notifications.pending.badge"
                }}</span>
            </h3>
            <p class="sa-card__description">
              {{i18n "sysaru_app.admin.notifications.pending.description"}}
            </p>
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.notifications.pending.assignment_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.notifications.pending.assignment_description"
                  }}</span>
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

      {{! ── Allowance, managed delivery only ── }}
      {{#if @controller.showAllowance}}
        <div class="sa-card sa-card--features">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              {{@controller.quotaTitle}}
              {{#if @controller.quota.plan}}
                <span class="sa-lock-badge">{{@controller.quota.plan}}</span>
              {{/if}}
            </h3>
            <p class="sa-card__description">
              {{@controller.quotaDescription}}
            </p>

            {{#if @controller.pushPaused}}
              <p class="sa-quota__note sa-quota__note--alert">
                {{i18n "sysaru_app.admin.notifications.allowance.paused"}}
              </p>
            {{/if}}

            {{#if @controller.quotaPending}}
              <p class="sa-quota__note">
                {{i18n "sysaru_app.admin.notifications.allowance.not_reported"}}
              </p>
            {{else if @controller.quotaCapped}}
              <div class="sa-quota">
                <div class="sa-quota__head">
                  <span
                    class="sa-quota__count"
                  >{{@controller.quotaCount}}</span>
                  <span
                    class="sa-quota__of"
                  >{{@controller.quotaOfLabel}}</span>
                  <span
                    class="sa-quota__remaining"
                  >{{@controller.quotaRemainingLabel}}</span>
                </div>
                <div class="sa-quota__bar">
                  <div
                    class="sa-quota__fill {{@controller.quotaBarClass}}"
                    style={{@controller.quotaBarStyle}}
                  ></div>
                </div>
                {{#if @controller.quotaExhausted}}
                  <p class="sa-quota__note sa-quota__note--alert">
                    {{@controller.quotaExhaustedLabel}}
                  </p>
                {{else if @controller.quotaNearLimit}}
                  <p class="sa-quota__note sa-quota__note--warn">
                    {{@controller.quotaNearLimitLabel}}
                  </p>
                {{/if}}
                {{#if @controller.fairUseLabel}}
                  <p
                    class="sa-quota__note
                      {{if @controller.fairUseOver 'sa-quota__note--warn'}}"
                  >
                    {{@controller.fairUseLabel}}
                  </p>
                {{/if}}
              </div>
            {{else}}
              <div class="sa-quota">
                <div class="sa-quota__head">
                  <span
                    class="sa-quota__count"
                  >{{@controller.quota.sends_today}}</span>
                  <span class="sa-quota__of">{{i18n
                      "sysaru_app.admin.notifications.allowance.no_limit"
                    }}</span>
                </div>
              </div>
            {{/if}}

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.notifications.allowance.usage_title"
                    }}</span>
                  {{#if @controller.quotaReported}}
                    <span class="sa-row__desc">
                      {{i18n
                        "sysaru_app.admin.notifications.allowance.usage_description"
                        sends=@controller.quota.sends_30d
                        devices=@controller.quota.devices_30d
                      }}
                    </span>
                  {{/if}}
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
            {{i18n "sysaru_app.admin.notifications.toggle.title"}}
            {{#unless @controller.pushAvailable}}
              <span class="sa-lock-badge">{{i18n
                  "sysaru_app.admin.notifications.setup_required"
                }}</span>
            {{/unless}}
          </h3>
          <p class="sa-card__description">
            {{i18n
              "sysaru_app.admin.notifications.toggle.description"
            }}{{#unless @controller.pushAvailable}}{{#if
                @controller.usingCustomRelay
              }}{{i18n
                  "sysaru_app.admin.notifications.toggle.needs_relay"
                }}{{else}}{{i18n
                  "sysaru_app.admin.notifications.toggle.needs_activation"
                }}{{/if}}{{/unless}}
          </p>
          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.notifications.toggle.enabled_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.notifications.toggle.enabled_description"
                  }}</span>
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
            {{i18n "sysaru_app.admin.notifications.registered_devices"}}
            {{#unless @controller.pushAvailable}}
              <span class="sa-lock-badge">{{i18n
                  "sysaru_app.admin.notifications.setup_required"
                }}</span>
            {{/unless}}
          </h3>
          <div class={{unless @controller.pushAvailable "sa-locked-body"}}>
            <div class="sa-device-stats">
              <div class="sa-device-stat">
                <div class="sa-device-stat__icon sa-device-stat__icon--total">
                  <svg
                    viewBox="0 -960 960 960"
                    width="24"
                    height="24"
                    fill="white"
                  ><path
                      d="M280-40q-33 0-56.5-23.5T200-120v-720q0-33 23.5-56.5T280-920h400q33 0 56.5 23.5T760-840v720q0 33-23.5 56.5T680-40H280Zm0-120v40h400v-40H280Zm0-80h400v-480H280v480Zm0-560h400v-40H280v40Z"
                    /></svg>
                </div>
                <span
                  class="sa-device-stat__value"
                >{{@controller.computedStats.total}}</span>
                <span class="sa-device-stat__label">{{i18n
                    "sysaru_app.admin.notifications.devices.stat_total"
                  }}</span>
              </div>
              <div class="sa-device-stat">
                <div class="sa-device-stat__icon sa-device-stat__icon--ios">
                  <svg
                    viewBox="0 0 24 24"
                    width="22"
                    height="22"
                    fill="white"
                  ><path
                      d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"
                    /></svg>
                </div>
                <span
                  class="sa-device-stat__value"
                >{{@controller.computedStats.ios}}</span>
                <span class="sa-device-stat__label">iOS</span>
              </div>
              <div class="sa-device-stat">
                <div class="sa-device-stat__icon sa-device-stat__icon--android">
                  <svg
                    viewBox="0 0 24 24"
                    width="22"
                    height="22"
                    fill="white"
                  ><path
                      d="M17.6 11.48l1.74-3c.17-.3.07-.68-.22-.85-.3-.17-.68-.07-.85.22l-1.76 3.06c-1.33-.6-2.81-.95-4.41-.95s-3.09.35-4.42.95L5.87 7.85c-.17-.29-.55-.39-.85-.22-.29.17-.39.55-.22.85l1.74 3C3.69 13.21 1.72 16 1.5 19.5h21c-.22-3.5-2.19-6.29-4.9-8.02zM7 17.25c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1zm10 0c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1z"
                    /></svg>
                </div>
                <span
                  class="sa-device-stat__value"
                >{{@controller.computedStats.android}}</span>
                <span class="sa-device-stat__label">Android</span>
              </div>
              <div class="sa-device-stat">
                <div class="sa-device-stat__icon sa-device-stat__icon--macos">
                  <svg
                    viewBox="0 0 24 24"
                    width="22"
                    height="22"
                    fill="white"
                  ><path
                      d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"
                    /></svg>
                </div>
                <span
                  class="sa-device-stat__value"
                >{{@controller.computedStats.macos}}</span>
                <span class="sa-device-stat__label">macOS</span>
              </div>
            </div>
            <div class="sa-cleanup-row">
              <DButton
                @label="sysaru_app.admin.notifications.run_cleanup"
                @icon="trash-can"
                @isLoading={{@controller.isCleaning}}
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
            {{i18n "sysaru_app.admin.notifications.find.title"}}
            {{#unless @controller.pushAvailable}}
              <span class="sa-lock-badge">{{i18n
                  "sysaru_app.admin.notifications.setup_required"
                }}</span>
            {{/unless}}
          </h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.notifications.find.description"
            }}</p>
          <div class={{unless @controller.pushAvailable "sa-locked-body"}}>
            <div class="sa-search-row">
              <input
                type="text"
                class="sa-input"
                placeholder={{i18n
                  "sysaru_app.admin.notifications.search_placeholder"
                }}
                value={{@controller.searchUsername}}
                {{on "input" @controller.updateSearchUsername}}
              />
              <DButton
                @label="sysaru_app.admin.notifications.search"
                @icon="magnifying-glass"
                @isLoading={{@controller.isSearching}}
                {{on "click" @controller.searchDevices}}
                class="btn-primary btn-small"
              />
            </div>

            {{#if @controller.isSearching}}
              <p class="sysaru-admin__empty">{{i18n
                  "sysaru_app.admin.notifications.find.searching"
                }}</p>
            {{else if @controller.hasSearched}}
              {{#if @controller.searchResults.length}}
                <table class="d-admin-table sysaru-admin__table">
                  <thead>
                    <tr>
                      <th>{{i18n "sysaru_app.admin.notifications.user"}}</th>
                      <th>{{i18n
                          "sysaru_app.admin.notifications.platform"
                        }}</th>
                      <th>{{i18n
                          "sysaru_app.admin.notifications.registered"
                        }}</th>
                      <th></th>
                    </tr>
                  </thead>
                  <tbody>
                    {{#each @controller.searchResults as |sub|}}
                      <tr class="d-admin-row__content">
                        <td class="d-admin-row__overview">
                          <a
                            href={{getURL
                              (concat
                                "/admin/users/" sub.user_id "/" sub.username
                              )
                            }}
                          >
                            {{sub.username}}
                          </a>
                        </td>
                        <td class="d-admin-row__detail">{{sub.platform}}</td>
                        <td class="d-admin-row__detail">{{dFormatDate
                            sub.created_at
                          }}</td>
                        <td class="d-admin-row__controls">
                          <DButton
                            @label="sysaru_app.admin.notifications.test_push"
                            @icon="paper-plane"
                            @disabled={{@controller.busySubscriptionId}}
                            {{on "click" (fn @controller.sendTestPush sub)}}
                            class="btn-small btn-default"
                          />
                          <DButton
                            @label="sysaru_app.admin.notifications.remove"
                            @icon="trash-can"
                            {{on
                              "click"
                              (fn @controller.removeSubscription sub)
                            }}
                            @disabled={{@controller.busySubscriptionId}}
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
