import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { i18n } from "discourse-i18n";

export default class SaLicenseLock extends Component {
  @action
  scrollToActivate() {
    document
      .querySelector(".sa-push-activate")
      ?.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  <template>
    <div class="sa-license-lock">
      <div class="sa-license-lock__content">
        <span class="sa-license-lock__icon">
          <svg viewBox="0 -960 960 960" width="22" height="22">
            <path
              d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm240-200q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80Z"
            />
          </svg>
        </span>
        <span class="sa-license-lock__text">{{i18n
            "sysaru_app.admin.license_lock.text"
          }}</span>
        <button
          type="button"
          class="sa-license-lock__btn"
          {{on "click" this.scrollToActivate}}
        >{{i18n "sysaru_app.admin.license_lock.button"}}</button>
      </div>
    </div>
  </template>
}
