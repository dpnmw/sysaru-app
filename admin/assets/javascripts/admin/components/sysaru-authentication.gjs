import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import SaPageLayout from "./sa-page-layout";

export default class SysaruAuthentication extends Component {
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
              App Login Permission
            </h3>
            <p class="sa-card__description">
              What the app is allowed to do when someone signs in.
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Enable Native Login</span>
                  <span class="sa-row__desc">Disables browser login and uses
                    native app login instead. Off by default. Only takes
                    effect while the forum has no other way to sign in:
                    DiscourseConnect and social logins can only be completed
                    in a browser, so with any of them on, members use browser
                    login.</span>
                  {{#if @controller.nativeLoginEnabled}}
                    {{#if @controller.nativeLoginBlocked}}
                      <span class="sa-row__notice sa-row__notice--warn">Native
                        login is on but not in use: this forum signs members in
                        with
                        {{@controller.externalProvidersLabel}}, which the app
                        can only do through the browser. Members see browser
                        login until those are turned off under
                        <a href="/admin/config/login-and-authentication">Login
                          settings</a>.</span>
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
                  <span class="sa-row__title">Login with Email Code</span>
                  <span class="sa-row__desc">Adds an Email Code tab beside the
                    password form. Members enter their address, receive a six
                    digit code and sign in without a password. Needs native
                    login.</span>
                  {{#unless @controller.loginCodeSupported}}
                    <span class="sa-row__notice sa-row__notice--warn">This
                      Discourse version does not have email code login. Update
                      the forum to use it.</span>
                  {{else}}
                    {{#if @controller.loginCodeEnabled}}
                      {{#unless @controller.loginCodeCoreEnabled}}
                        <span class="sa-row__notice sa-row__notice--warn">Codes
                          are not being sent. Discourse's own "Enable local
                          logins via code" is off, or local logins via email
                          are disabled. Turn it on under
                          <a href="/admin/config/upcoming-changes">Upcoming
                            changes</a>
                          and check
                          <a href="/admin/config/login-and-authentication">Login
                            settings</a>.</span>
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
                  <span class="sa-row__title">Create Accounts with Email Code</span>
                  <span class="sa-row__desc">Lets an address the forum has
                    never seen sign up from the Email Code tab. The account gets
                    a random username the member can change later. Off means
                    unknown addresses receive nothing.</span>
                  {{#if @controller.loginCodeSignupEnabled}}
                    {{#unless @controller.registrationsOpen}}
                      <span class="sa-row__notice sa-row__notice--warn">Nobody
                        can sign up this way yet: the forum's
                        "{{@controller.registrationsBlocker}}" setting blocks new
                        accounts. Change it under
                        <a href="/admin/config/login-and-authentication">Login
                          settings</a>
                        to allow account creation with a code.</span>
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
              App Redirect Scheme
            </h3>
            <p class="sa-card__description">
              How browser sign-in finds its way back to the app.
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Allowed Redirect</span>
                  <span class="sa-row__desc">Lets browser sign-in return to the
                    Sysaru app on its own
                    <code>sysaru://</code>
                    scheme. The plugin adds it to Discourse's allowed user API
                    redirects when it starts. Without it the app falls back to
                    Discourse's own scheme, which the Discourse Hub app can
                    intercept on the same device.</span>
                  {{#unless @controller.appSchemeRedirect}}
                    <span class="sa-row__notice sa-row__notice--warn">The scheme
                      is not in
                      <a href="/admin/config/login-and-authentication">allowed
                        user api auth redirects</a>. The forum may not have
                      restarted since the plugin was updated, or the entry was
                      removed. Add it now to switch the app over without a
                      restart.</span>
                  {{/unless}}
                </div>
                <div class="sa-row__control sa-row__control--auto sa-row__control--stack">
                  {{#if @controller.appSchemeRedirect}}
                    <span class="sa-auth-badge sa-auth-badge--on">Whitelisted</span>
                  {{else}}
                    <span class="sa-auth-badge sa-auth-badge--off">Missing</span>
                    <DButton
                      @translatedLabel="Add now"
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
              Active App Sessions
            </h3>
            <p class="sa-card__description">
              Devices signed in through native login right now.
            </p>
            <div class="sa-auth-stat">
              <span class="sa-auth-stat__num">{{@model.active_mobile_keys_count}}</span>
              <span class="sa-auth-stat__label">active sessions</span>
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
