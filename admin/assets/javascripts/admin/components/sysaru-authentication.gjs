import Component from "@glimmer/component";
import SaPageLayout from "./sa-page-layout";

function statusBadge(enabled) {
  return enabled ? "✓ Enabled" : "✗ Disabled";
}

function statusClass(enabled) {
  return enabled
    ? "sa-auth-badge sa-auth-badge--on"
    : "sa-auth-badge sa-auth-badge--off";
}

function enforceLabel(value) {
  switch (value) {
    case "all":
      return "Enforced for all users";
    case "staff":
      return "Enforced for staff";
    default:
      return "Not enforced";
  }
}

function enforceClass(value) {
  return value && value !== "no"
    ? "sa-auth-badge sa-auth-badge--on"
    : "sa-auth-badge sa-auth-badge--off";
}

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

        {{! ── How Native Login Works ── }}
        <div class="sa-card sa-card--admin">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M480-80q-139.67-35-229.83-161.5Q160-368.67 160-520.67v-240l320-120 320 120v240q0 152-90.17 278.5T480-80Z" /></svg>
              </span>
              Native Login
            </h3>
            <p class="sa-card__description">
              The Sysaru plugin handles login natively — no browser approval screen required.
              Users log in directly inside the app. A
              <strong>UserApiKey</strong>
              is created using the same internal Discourse flow the browser approval screen uses, so it appears in each user's Security settings and can be revoked at any time.
            </p>

            <div class="sa-auth-flow">
              <div class="sa-auth-flow__step">
                <span class="sa-auth-flow__num">1</span>
                <span>User enters credentials in the app</span>
              </div>
              <div class="sa-auth-flow__arrow">↓</div>
              <div class="sa-auth-flow__step">
                <span class="sa-auth-flow__num">2</span>
                <span>Plugin validates credentials &amp; 2FA server-side</span>
              </div>
              <div class="sa-auth-flow__arrow">↓</div>
              <div class="sa-auth-flow__step">
                <span class="sa-auth-flow__num">3</span>
                <span>UserApiKey created — visible in Security settings</span>
              </div>
              <div class="sa-auth-flow__arrow">↓</div>
              <div class="sa-auth-flow__step">
                <span class="sa-auth-flow__num">4</span>
                <span>Key returned to app — used for all API calls</span>
              </div>
              <div class="sa-auth-flow__arrow">↓</div>
              <div class="sa-auth-flow__step">
                <span class="sa-auth-flow__num">5</span>
                <span>Key deleted automatically on logout</span>
              </div>
            </div>
          </div>
        </div>

        {{! ── Site Login Methods ── }}
        <div class="sa-card sa-card--settings">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M480-80q-82 0-155-31.5T197.5-197.5Q143-252 111.5-325T80-480q0-83 31.5-155.5t86-127Q252-817 325-848.5T480-880q83 0 155.5 31.5t127 86q54.5 54.5 86 127T880-480q0 82-31.5 155t-86 127.5q-54.5 54.5-127 86T480-80Z" /></svg>
              </span>
              Login Methods Detected
            </h3>
            <p class="sa-card__description">
              Read directly from your Discourse site settings. The app's login screen renders only the methods that are enabled.
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Email / Password</span>
                  <span class="sa-row__desc">Native — no browser required. Full 2FA support.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{statusClass @model.local_login}}>{{statusBadge
                      @model.local_login
                    }}</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Google</span>
                  <span class="sa-row__desc">Native SDK — no browser required when using native Google Sign In.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{statusClass @model.google}}>{{statusBadge
                      @model.google
                    }}</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Apple</span>
                  <span class="sa-row__desc">Native SDK — no browser required when using native Apple Sign In.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{statusClass @model.apple}}>{{statusBadge
                      @model.apple
                    }}</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Facebook</span>
                  <span class="sa-row__desc">Native SDK — no browser required when using native Facebook Login.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{statusClass @model.facebook}}>{{statusBadge
                      @model.facebook
                    }}</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">GitHub</span>
                  <span class="sa-row__desc">Requires browser flow — no native GitHub SDK available.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{statusClass @model.github}}>{{statusBadge
                      @model.github
                    }}</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">DiscourseConnect (SSO)</span>
                  <span class="sa-row__desc">Requires browser flow — SSO delegates auth to an external provider.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{statusClass @model.discourse_connect}}>{{statusBadge
                      @model.discourse_connect
                    }}</span>
                </div>
              </div>
            </div>
          </div>
        </div>

        {{! ── 2FA Support ── }}
        <div class="sa-card sa-card--features">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M280-280h160v-160H280v160Zm0-240h160v-160H280v160Zm240 240h160v-160H520v160Zm0-240h160v-160H520v160ZM200-120q-33 0-56.5-23.5T120-200v-560q0-33 23.5-56.5T200-840h560q33 0 56.5 23.5T840-760v560q0 33-23.5 56.5T760-120H200Z" /></svg>
              </span>
              Two-Factor Authentication
            </h3>
            <p class="sa-card__description">
              The plugin handles 2FA natively for TOTP and backup codes via Discourse's own
              <code>authenticate_second_factor</code>
              path — backup codes are consumed on use. Hardware security keys gracefully fall back to the browser.
            </p>

            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">TOTP (Authenticator App)</span>
                  <span class="sa-row__desc">Google Authenticator, Authy, 1Password — fully native, no browser.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Supported</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Backup Codes</span>
                  <span class="sa-row__desc">One-time recovery codes — fully native, single-use enforced.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Supported</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Security Keys (YubiKey, WebAuthn)</span>
                  <span class="sa-row__desc">Requires browser — app falls back gracefully with a clear message.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--off">⚠ Browser fallback</span>
                </div>
              </div>

              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Site-wide 2FA Enforcement</span>
                  <span class="sa-row__desc">Mirrors
                    <code>enforce_second_factor</code>
                    site setting. Users without 2FA are sent to the browser to enroll.</span>
                </div>
                <div class="sa-row__control">
                  <span class={{enforceClass @model.enforce_second_factor}}>{{enforceLabel
                      @model.enforce_second_factor
                    }}</span>
                </div>
              </div>
            </div>
          </div>
        </div>

        {{! ── Active Sessions ── }}
        <div class="sa-card sa-card--community">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M40-160v-112q0-34 17.5-62.5T104-378q62-31 126-46.5T360-440q66 0 130 15.5T616-378q29 15 46.5 43.5T680-272v112H40Zm720 0v-120q0-44-24.5-84.5T666-434q51 6 96 20.5t84 35.5q36 20 55 44.5t19 53.5v120H760ZM360-480q-66 0-113-47t-47-113q0-66 47-113t113-47q66 0 113 47t47 113q0 66-47 113t-113 47Z" /></svg>
              </span>
              Active App Sessions
            </h3>
            <p class="sa-card__description">
              Users currently logged into the mobile app via native login. Each session is a
              <code>UserApiKey</code>
              visible in that user's Security settings and revocable at any time.
            </p>
            <div class="sa-auth-stat">
              <span class="sa-auth-stat__num">{{@model.active_mobile_keys_count}}</span>
              <span class="sa-auth-stat__label">active sessions</span>
            </div>
          </div>
        </div>

        {{! ── Security Notes ── }}
        <div class="sa-card sa-card--legal">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M479.99-689.33q15.01 0 25.18-10.16 10.16-10.15 10.16-25.17 0-15.01-10.15-25.17Q495.02-760 480.01-760q-15.01 0-25.18 10.15-10.16 10.16-10.16 25.17 0 15.01 10.15 25.18 10.16 10.17 25.17 10.17ZM446.67-364.67h66.66V-612h-66.66v247.33ZM80-80v-733.33q0-27 19.83-46.84Q119.67-880 146.67-880h666.66q27 0 46.84 19.83Q880-840.33 880-813.33v506.66q0 27-19.83 46.84Q840.33-240 813.33-240H240L80-80Z" /></svg>
              </span>
              Security Notes
            </h3>
            <div class="sa-fields">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Rate Limiting</span>
                  <span class="sa-row__desc">Honors core
                    <code>max_logins_per_ip_per_hour</code>
                    /
                    <code>per_minute</code>
                    plus 10 attempts per username per hour. Brute-force protected.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Active</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Allowed Groups</span>
                  <span class="sa-row__desc">Same gate as the browser approval flow
                    (<code>user_api_key_allowed_groups</code>). Staff bypass.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">{{if
                      @model.user_api_key_allowed_groups
                      "✓ Configured"
                      "Default"
                    }}</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Approval &amp; Activation Gates</span>
                  <span class="sa-row__desc">Suspended, unapproved, unactivated, or unconfirmed-email accounts cannot mint a key.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Enforced</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Key Lifetime</span>
                  <span class="sa-row__desc">Keys are deleted on logout. A fresh key replaces any prior key for this client on each login.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Session-scoped</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">User Visibility</span>
                  <span class="sa-row__desc">Every key appears in Profile → Security → Active Apps. Users can revoke at any time.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Transparent</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title">Credential Logging</span>
                  <span class="sa-row__desc">Passwords and tokens are never logged. Failed logins are recorded as
                    <code>UserHistory#failed_log_in</code>
                    against the targeted account.</span>
                </div>
                <div class="sa-row__control">
                  <span class="sa-auth-badge sa-auth-badge--on">✓ Safe</span>
                </div>
              </div>
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
