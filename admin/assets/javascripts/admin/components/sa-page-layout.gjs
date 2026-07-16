import Component from "@glimmer/component";
import DPageSubheader from "discourse/components/d-page-subheader";
import { i18n } from "discourse-i18n";
import APP_VERSION from "./sa-version";
export default class SaPageLayout extends Component {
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
            <span class="sa-page__version-badge">v{{APP_VERSION}}</span>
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
          Powered by <a href="https://sysaru.app" target="_blank" rel="noopener noreferrer">Sysaru</a> — A Social App for Online Communities
        </p>
        <p class="sa-page__footer-copy">
          &copy; {{this.currentYear}} <a href="https://dpnmediaworks.com" target="_blank" rel="noopener noreferrer">DPN MEDIA WORKS</a>. All rights reserved.
        </p>
      </div>

    </section>
  </template>
}
