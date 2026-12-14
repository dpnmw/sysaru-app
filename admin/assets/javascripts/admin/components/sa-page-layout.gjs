import Component from "@glimmer/component";
import { trustHTML } from "@ember/template";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import appVersion from "./sa-version";

// The two links in the footer. Kept out of the locale files so a translator
// never carries a URL.
const SYSARU_URL = "https://sysaru.com";
const DPN_URL = "https://dpnmediaworks.com";

export default class SaPageLayout extends Component {
  version = appVersion;

  get currentYear() {
    return new Date().getFullYear();
  }

  <template>
    <section class="sa-page">

      {{! ── Hero ── }}
      <div class="sa-page__hero">
        <div class="sa-page__hero-glow"></div>
        <div class="sa-page__hero-content">
          <div class="sa-page__icon">
            {{yield to="icon"}}
          </div>
          <DPageSubheader
            @titleLabel={{i18n @titleLabel}}
            @descriptionLabel={{i18n @descriptionLabel}}
          />
          <div class="sa-page__version">
            <span class="sa-page__version-badge">v{{this.version}}</span>
          </div>
        </div>
      </div>

      {{! ── Content ── }}
      <div class="sa-page__content">
        {{yield to="content"}}
      </div>

      {{! ── Footer ── }}
      <div class="sa-page__footer">
        <div class="sa-page__footer-divider"></div>
        <p class="sa-page__footer-text">
          {{trustHTML
            (i18n "sysaru_app.admin.footer.powered_by" url=SYSARU_URL)
          }}
        </p>
        <p class="sa-page__footer-copy">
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
