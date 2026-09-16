import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import { trustHTML } from "@ember/template";
import DButton from "discourse/components/d-button";
import { i18n } from "discourse-i18n";
import SaPageLayout from "./sa-page-layout";

// Admin paths the notices link to. Kept here rather than in the locale files
// so a translator never has to carry a URL, and a path that moves is changed
// once.
const LOGIN_SETTINGS_URL = "/admin/config/login-and-authentication";
const UPCOMING_CHANGES_URL = "/admin/config/upcoming-changes";
// The scheme the app registers. Shown in the redirect description.
const APP_SCHEME = "sysaru://";

export default class SaAuthentication extends Component {
  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.authentication.title"
      @descriptionLabel="sysaru_app.admin.authentication.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm240-200q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80Z" />
        </svg>
      </:icon>
      <:content>

        {{! ── App Login Permission ── }}
        <div class="sa-card sa-card--admin">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M480-80q-139.67-35-229.83-161.5Q160-368.67 160-520.67v-240l320-120 320 120v240q0 152-90.17 278.5T480-80Z" /></svg>
              </span>
              {{i18n "sysaru_app.admin.authentication.permission.title"}}
            </h3>
            <p class="sa-card__description">
              {{i18n "sysaru_app.admin.authentication.permission.description"}}
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.authentication.native_login.title"
                    }}</span>
                  <span class="sa-row__desc">{{i18n
                      "sysaru_app.admin.authentication.native_login.description"
                    }}</span>
                  {{#if @controller.nativeLoginEnabled}}
                    {{#if @controller.nativeLoginBlocked}}
                      {{! The notice carries a link, so the string holds the
                          anchor and the path is interpolated in. }}
                      <span class="sa-row__notice sa-row__notice--warn">{{trustHTML
                          (i18n
                            "sysaru_app.admin.authentication.native_login.blocked"
                            providers=@controller.externalProvidersLabel
                            url=LOGIN_SETTINGS_URL
                          )
                        }}</span>
                    {{/if}}
                  {{/if}}
                </div>
                {{! --auto, not the default flex: 1 — a lone toggle does not
                    need half the row, and taking it squeezed the description
                    into a narrow column. }}
                <div class="sa-row__control sa-row__control--auto">
                  <label class="sa-toggle">
                    <input
                      type="checkbox"
                      checked={{@controller.nativeLoginEnabled}}
                      {{on "change" @controller.toggleNativeLogin}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                </div>
              </div>

              {{! ── Email code login: a second tab on the native login screen ── }}
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.authentication.login_code.title"
                    }}</span>
                  <span class="sa-row__desc">{{i18n
                      "sysaru_app.admin.authentication.login_code.description"
                    }}</span>
                  {{#unless @controller.loginCodeSupported}}
                    <span class="sa-row__notice sa-row__notice--warn">{{i18n
                        "sysaru_app.admin.authentication.login_code.unsupported"
                      }}</span>
                  {{else}}
                    {{#if @controller.loginCodeEnabled}}
                      {{#unless @controller.loginCodeCoreEnabled}}
                        <span class="sa-row__notice sa-row__notice--warn">{{trustHTML
                            (i18n
                              "sysaru_app.admin.authentication.login_code.not_sending"
                              upcoming_url=UPCOMING_CHANGES_URL
                              login_url=LOGIN_SETTINGS_URL
                            )
                          }}</span>
                      {{/unless}}
                    {{/if}}
                  {{/unless}}
                </div>
                <div class="sa-row__control sa-row__control--auto">
                  <label
                    class="sa-toggle
                      {{if @controller.loginCodeLocked 'sa-toggle--disabled'}}"
                  >
                    <input
                      type="checkbox"
                      checked={{@controller.loginCodeEnabled}}
                      disabled={{@controller.loginCodeLocked}}
                      {{on "change" @controller.toggleLoginCode}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                </div>
              </div>

              {{! ── Code signup: the same code may create an account ── }}
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.authentication.signup_code.title"
                    }}</span>
                  <span class="sa-row__desc">{{i18n
                      "sysaru_app.admin.authentication.signup_code.description"
                    }}</span>
                  {{#if @controller.loginCodeSignupEnabled}}
                    {{#unless @controller.registrationsOpen}}
                      <span class="sa-row__notice sa-row__notice--warn">{{trustHTML
                          (i18n
                            "sysaru_app.admin.authentication.signup_code.blocked"
                            setting=@controller.registrationsBlocker
                            url=LOGIN_SETTINGS_URL
                          )
                        }}</span>
                    {{/unless}}
                  {{/if}}
                </div>
                <div class="sa-row__control sa-row__control--auto">
                  <label
                    class="sa-toggle
                      {{if
                        @controller.loginCodeSignupLocked
                        'sa-toggle--disabled'
                      }}"
                  >
                    <input
                      type="checkbox"
                      checked={{@controller.loginCodeSignupEnabled}}
                      disabled={{@controller.loginCodeSignupLocked}}
                      {{on "change" @controller.toggleLoginCodeSignup}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                </div>
              </div>
            </div>
          </div>
        </div>

        {{! ── App Redirect Scheme: how browser sign-in gets back to the app ── }}
        <div class="sa-card sa-card--settings">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M440-280H280q-83 0-141.5-58.5T80-480q0-83 58.5-141.5T280-680h160v80H280q-50 0-85 35t-35 85q0 50 35 85t85 35h160v80ZM320-440v-80h320v80H320Zm200 160v-80h160q50 0 85-35t35-85q0-50-35-85t-85-35H520v-80h160q83 0 141.5 58.5T880-480q0 83-58.5 141.5T680-280H520Z" /></svg>
              </span>
              {{i18n "sysaru_app.admin.authentication.redirect.title"}}
            </h3>
            <p class="sa-card__description">
              {{i18n "sysaru_app.admin.authentication.redirect.description"}}
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">{{i18n
                      "sysaru_app.admin.authentication.redirect.allowed_title"
                    }}</span>
                  {{! The scheme is shown in a <code> element inside the
                      sentence, so the string carries the markup. }}
                  <span class="sa-row__desc">{{trustHTML
                      (i18n
                        "sysaru_app.admin.authentication.redirect.allowed_description"
                        scheme=APP_SCHEME
                      )
                    }}</span>
                  {{#unless @controller.appSchemeRedirect}}
                    <span class="sa-row__notice sa-row__notice--warn">{{trustHTML
                        (i18n
                          "sysaru_app.admin.authentication.redirect.missing"
                          url=LOGIN_SETTINGS_URL
                        )
                      }}</span>
                  {{/unless}}
                </div>
                <div class="sa-row__control sa-row__control--auto sa-row__control--stack">
                  {{#if @controller.appSchemeRedirect}}
                    <span class="sa-auth-badge sa-auth-badge--on">{{i18n
                        "sysaru_app.admin.authentication.redirect.badge_allowed"
                      }}</span>
                  {{else}}
                    <span class="sa-auth-badge sa-auth-badge--off">{{i18n
                        "sysaru_app.admin.authentication.redirect.badge_missing"
                      }}</span>
                    <DButton
                      @label="sysaru_app.admin.authentication.redirect.add_now"
                      @icon="wrench"
                      @isLoading={{@controller.repairingRedirect}}
                      @action={{@controller.repairRedirect}}
                      class="btn-primary btn-small"
                    />
                  {{/if}}
                </div>
              </div>
            </div>
          </div>
        </div>

        {{! ── Active Sessions (live count) ── }}
        <div class="sa-card sa-card--community">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M40-160v-112q0-34 17.5-62.5T104-378q62-31 126-46.5T360-440q66 0 130 15.5T616-378q29 15 46.5 43.5T680-272v112H40Zm720 0v-120q0-44-24.5-84.5T666-434q51 6 96 20.5t84 35.5q36 20 55 44.5t19 53.5v120H760ZM360-480q-66 0-113-47t-47-113q0-66 47-113t113-47q66 0 113 47t47 113q0 66-47 113t-113 47Z" /></svg>
              </span>
              {{i18n "sysaru_app.admin.authentication.sessions.title"}}
            </h3>
            <p class="sa-card__description">
              {{i18n "sysaru_app.admin.authentication.sessions.description"}}
            </p>
            <div class="sa-auth-stat">
              <span class="sa-auth-stat__num">{{@model.active_mobile_keys_count}}</span>
              <span class="sa-auth-stat__label">{{i18n
                  "sysaru_app.admin.authentication.sessions.label"
                }}</span>
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
