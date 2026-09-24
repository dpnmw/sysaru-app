import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import appVersion from "./sa-version";

// The two links in the footer. Kept out of the locale files so a translator
// never carries a URL.
const SYSARU_URL = "https://sysaru.app";
const DPN_URL = "https://dpnmediaworks.com";

export default class SaOverview extends Component {
  version = appVersion;

  get currentYear() {
    return new Date().getFullYear();
  }

  <template>
    <section class="sa-overview">

      {{! ── Hero ── }}
      <div class="sa-overview__hero">
        <div class="sa-overview__hero-glow"></div>
        <div class="sa-overview__hero-content">
          <div class="sa-overview__logo">
            <svg viewBox="0 0 384 512" width="24" height="24" fill="white"><path
                d="M16 64C16 28.7 44.7 0 80 0L304 0c35.3 0 64 28.7 64 64l0 384c0 35.3-28.7 64-64 64L80 512c-35.3 0-64-28.7-64-64L16 64zM144 448c0 8.8 7.2 16 16 16l64 0c8.8 0 16-7.2 16-16s-7.2-16-16-16l-64 0c-8.8 0-16 7.2-16 16zM304 64L80 64l0 320 224 0 0-320z"
              /></svg>
          </div>
          <DPageSubheader
            @titleLabel={{i18n "sysaru_app.admin.title"}}
            @descriptionLabel={{i18n "sysaru_app.admin.overview.description"}}
          />
          <div class="sa-overview__version">
            <span class="sa-overview__version-badge">v{{this.version}}</span>
          </div>
        </div>
      </div>

      {{! ── Native platforms ── }}
      <div class="sa-overview__platforms">
        <span class="sa-overview__platform">
          <svg viewBox="0 0 24 24"><path
              d="M17.6 11.48l1.74-3c.17-.3.07-.68-.22-.85-.3-.17-.68-.07-.85.22l-1.76 3.06c-1.33-.6-2.81-.95-4.41-.95s-3.09.35-4.42.95L5.87 7.85c-.17-.29-.55-.39-.85-.22-.29.17-.39.55-.22.85l1.74 3C3.69 13.21 1.72 16 1.5 19.5h21c-.22-3.5-2.19-6.29-4.9-8.02zM7 17.25c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1zm10 0c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1z"
            /></svg>
          {{i18n "sysaru_app.admin.overview.platforms.android"}}
        </span>
        <span class="sa-overview__platform">
          <svg viewBox="0 0 24 24"><path
              d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"
            /></svg>
          {{i18n "sysaru_app.admin.overview.platforms.ios"}}
        </span>
        <span class="sa-overview__platform">
          <svg viewBox="0 0 24 24"><path
              d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"
            /></svg>
          {{i18n "sysaru_app.admin.overview.platforms.ipad"}}
        </span>
        <span class="sa-overview__platform">
          <svg viewBox="0 0 24 24"><path
              d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.8-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M13 3.5c.73-.83 1.94-1.46 2.94-1.5.13 1.17-.34 2.35-1.04 3.19-.69.85-1.83 1.51-2.95 1.42-.15-1.15.41-2.35 1.05-3.11z"
            /></svg>
          {{i18n "sysaru_app.admin.overview.platforms.macos"}}
        </span>
      </div>

      {{! ── What is this ── }}
      <div class="sa-overview__intro">
        <p class="sa-overview__intro-text">
          {{i18n "sysaru_app.admin.overview.intro"}}
        </p>
      </div>

      {{! ── Feature Grid — one card per admin tab ── }}
      <div class="sa-overview__grid">

        <div class="sa-overview__feature">
          <div
            class="sa-overview__feature-icon sa-overview__feature-icon--blue"
          >
            <svg viewBox="0 -960 960 960" width="22" height="22" fill="white">
              <path
                d="M120-120v-80l80-80v160h-80Zm160 0v-240l80-80v320h-80Zm160 0v-320l80 81v239h-80Zm160 0v-239l80-80v319h-80Zm160 0v-400l80-80v480h-80ZM120-327v-113l280-280 160 160 280-280v113L560-447 400-607 120-327Z"
              />
            </svg>
          </div>
          <h3 class="sa-overview__feature-title">{{i18n
              "sysaru_app.admin.analytics.title"
            }}</h3>
          <p class="sa-overview__feature-desc">{{i18n
              "sysaru_app.admin.overview.cards.analytics"
            }}</p>
        </div>

        <div class="sa-overview__feature">
          <div
            class="sa-overview__feature-icon sa-overview__feature-icon--teal"
          >
            <svg viewBox="0 -960 960 960" width="22" height="22" fill="white">
              <path
                d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm240-200q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80Z"
              />
            </svg>
          </div>
          <h3 class="sa-overview__feature-title">{{i18n
              "sysaru_app.admin.authentication.title"
            }}</h3>
          <p class="sa-overview__feature-desc">{{i18n
              "sysaru_app.admin.overview.cards.authentication"
            }}</p>
        </div>

        <div class="sa-overview__feature">
          <div
            class="sa-overview__feature-icon sa-overview__feature-icon--gold"
          >
            <svg viewBox="0 -960 960 960" width="22" height="22" fill="white">
              <path
                d="M440-280H280q-83 0-141.5-58.5T80-480q0-83 58.5-141.5T280-680h160v80H280q-50 0-85 35t-35 85q0 50 35 85t85 35h160v80ZM320-440v-80h320v80H320Zm200 160v-80h160q50 0 85-35t35-85q0-50-35-85t-85-35H520v-80h160q83 0 141.5 58.5T880-480q0 83-58.5 141.5T680-280H520Z"
              />
            </svg>
          </div>
          <h3 class="sa-overview__feature-title">{{i18n
              "sysaru_app.admin.connect.title"
            }}</h3>
          <p class="sa-overview__feature-desc">{{i18n
              "sysaru_app.admin.overview.cards.connect"
            }}</p>
        </div>

        <div class="sa-overview__feature">
          <div
            class="sa-overview__feature-icon sa-overview__feature-icon--orange"
          >
            <svg viewBox="0 -960 960 960" width="22" height="22" fill="white">
              <path
                d="M446.67-120v-280L249.33-202.33l-47-47L400-446.67H120v-66.66h280.67l-198.34-198 47-47 197.34 197.66V-840h66.66v280l198-198.33 47 47-198.33 198h280v66.66H560.67l197.66 197.34-47 47-198-198.34V-120h-66.66Z"
              />
            </svg>
          </div>
          <h3 class="sa-overview__feature-title">{{i18n
              "sysaru_app.admin.features.title"
            }}</h3>
          <p class="sa-overview__feature-desc">{{i18n
              "sysaru_app.admin.overview.cards.features"
            }}</p>
        </div>

        <div class="sa-overview__feature">
          <div
            class="sa-overview__feature-icon sa-overview__feature-icon--pink"
          >
            <svg viewBox="0 -960 960 960" width="22" height="22" fill="white">
              <path
                d="M160-200v-66.67h80v-296q0-83.66 49.67-149.5Q339.33-778 420-796v-24q0-25 17.5-42.5T480-880q25 0 42.5 17.5T540-820v24q80.67 18 130.33 83.83Q720-646.33 720-562.67v296h80V-200H160Zm320 120q-33 0-56.5-23.5T400-160h160q0 33-23.5 56.5T480-80Z"
              />
            </svg>
          </div>
          <h3 class="sa-overview__feature-title">{{i18n
              "sysaru_app.admin.notifications.title"
            }}</h3>
          <p class="sa-overview__feature-desc">{{i18n
              "sysaru_app.admin.overview.cards.notifications"
            }}</p>
        </div>

        <div class="sa-overview__feature">
          <div
            class="sa-overview__feature-icon sa-overview__feature-icon--purple"
          >
            <svg viewBox="0 -960 960 960" width="22" height="22" fill="white">
              <path
                d="M478-240q21 0 35.5-14.5T528-290q0-21-14.5-35.5T478-340q-21 0-35.5 14.5T428-290q0 21 14.5 35.5T478-240Zm-36-154h74q0-33 7.5-52t42.5-52q26-26 41-49.5t15-56.5q0-56-41-86t-97-30q-57 0-92.5 30T342-618l66 26q5-18 22.5-39t53.5-21q32 0 48 17.5t16 38.5q0 20-12 37.5T506-526q-44 39-54 59t-10 73Zm38 314q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Z"
              />
            </svg>
          </div>
          <h3 class="sa-overview__feature-title">{{i18n
              "sysaru_app.admin.support.title"
            }}</h3>
          <p class="sa-overview__feature-desc">{{i18n
              "sysaru_app.admin.overview.cards.support"
            }}</p>
        </div>

      </div>

      {{! ── Footer ── }}
      <div class="sa-overview__footer">
        <div class="sa-overview__footer-divider"></div>
        <p class="sa-overview__footer-text">
          {{trustHTML
            (i18n "sysaru_app.admin.footer.powered_by" url=SYSARU_URL)
          }}
        </p>
        <p class="sa-overview__footer-copy">
          {{trustHTML
            (i18n
              "sysaru_app.admin.footer.copyright"
              year=this.currentYear
              url=DPN_URL
            )
          }}
        </p>
      </div>

    </section>
  </template>
}
