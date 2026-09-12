import Component from "@glimmer/component";
import { on } from "@ember/modifier";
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

        {{! ── Native Login ── }}
        <div class="sa-card sa-card--admin">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M480-80q-139.67-35-229.83-161.5Q160-368.67 160-520.67v-240l320-120 320 120v240q0 152-90.17 278.5T480-80Z" /></svg>
              </span>
              Native Login
            </h3>
            <p class="sa-card__description">
              Users sign in inside the app, with no browser approval screen. Each
              login mints a standard
              <code>UserApiKey</code>. Off by default: with it off the app opens
              the browser approval screen instead, which works on every forum.
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Native Login</span>
                  <span class="sa-row__desc">Let the app collect the password
                    itself. Turning this off sends the app to the browser and
                    closes the in-app login endpoints, so an older build cannot
                    keep using them.</span>
                </div>
                <div class="sa-row__control">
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
            </div>

            <div class="sa-points">
              <div class="sa-points__item">
                <span class="sa-points__title">Session-scoped keys</span>
                <span class="sa-points__desc">One key per device, dropped on logout.</span>
              </div>
              <div class="sa-points__item">
                <span class="sa-points__title">User revocable</span>
                <span class="sa-points__desc">Listed under Profile → Security → Active Apps.</span>
              </div>
              <div class="sa-points__item">
                <span class="sa-points__title">Native two-factor</span>
                <span class="sa-points__desc">TOTP and backup codes are verified in the app.</span>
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
