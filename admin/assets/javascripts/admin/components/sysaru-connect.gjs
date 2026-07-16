import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import { i18n } from "discourse-i18n";
import SaPageLayout from "./sa-page-layout";

export default class SysaruConnect extends Component {
  get listed() {
    return this.args.controller?.listed ?? false;
  }

  get isWorking() {
    return this.args.controller?.isWorking ?? false;
  }

  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.connect.title"
      @descriptionLabel="sysaru_app.admin.connect.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M440-280H280q-83 0-141.5-58.5T80-480q0-83 58.5-141.5T280-680h160v80H280q-50 0-85 35t-35 85q0 50 35 85t85 35h160v80ZM320-440v-80h320v80H320Zm200 160v-80h160q50 0 85-35t35-85q0-50-35-85t-85-35H520v-80h160q83 0 141.5 58.5T880-480q0 83-58.5 141.5T680-280H520Z" />
        </svg>
      </:icon>
      <:content>
        <div class="sa-card sa-card--features">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">Forum Directory</h3>
            <p class="sa-card__description">
              {{#if this.listed}}
                {{i18n "sysaru_app.admin.connect.status_listed"}}
              {{else}}
                {{i18n "sysaru_app.admin.connect.status_not_listed"}}
              {{/if}}
            </p>
            <div class="sa-connect__actions">
              {{#if this.listed}}
                <DButton
                  class="btn-danger"
                  @label="sysaru_app.admin.connect.remove_button"
                  @disabled={{this.isWorking}}
                  {{on "click" this.args.controller.remove}}
                />
              {{else}}
                <DButton
                  class="btn-primary"
                  @label="sysaru_app.admin.connect.list_button"
                  @disabled={{this.isWorking}}
                  {{on "click" this.args.controller.list}}
                />
              {{/if}}
            </div>
          </div>
        </div>
      </:content>
    </SaPageLayout>
  </template>
}
