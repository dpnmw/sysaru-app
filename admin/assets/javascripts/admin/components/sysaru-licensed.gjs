import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import { i18n } from "discourse-i18n";
import SaPageLayout from "./sa-page-layout";

function formatDate(iso) {
  if (!iso) {
    return "—";
  }
  const d = new Date(iso);
  return isNaN(d.getTime()) ? "—" : d.toLocaleDateString();
}

export default class SysaruLicensed extends Component {
  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.licensed.title"
      @descriptionLabel="sysaru_app.admin.licensed.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path
            d="M480-120q-139-35-229.5-159.5T160-556v-244l320-120 320 120v244q0 152-90.5 276.5T480-120Zm0-84q104-33 172-132t68-220v-189l-240-90-240 90v189q0 121 68 220t172 132Z"
          />
        </svg>
      </:icon>
      <:content>
        {{#let @controller as |c|}}
          <div class="sa-licensed__card">
            <h3>{{i18n "sysaru_app.admin.licensed.status_heading"}}</h3>
            {{#if c.status}}
              <div class="sa-licensed__meta">
                <span>{{i18n "sysaru_app.admin.licensed.status"}}:
                  <strong>{{c.status.status}}</strong></span>
                {{#if c.status.tier}}
                  <span>{{i18n "sysaru_app.admin.licensed.tier"}}:
                    <strong>{{c.status.tier}}</strong></span>
                {{/if}}
                {{#if c.status.expires_at}}
                  <span>{{i18n "sysaru_app.admin.licensed.expires"}}:
                    <strong>{{formatDate c.status.expires_at}}</strong></span>
                {{/if}}
                {{#if c.status.license_key_masked}}
                  <span>{{i18n "sysaru_app.admin.licensed.key"}}:
                    <strong>{{c.status.license_key_masked}}</strong></span>
                {{/if}}
              </div>
            {{else}}
              <p class="sa-licensed__hint">
                {{i18n "sysaru_app.admin.licensed.none"}}
              </p>
            {{/if}}
          </div>

          <div class="sa-licensed__card">
            <h3>{{i18n "sysaru_app.admin.licensed.activate_heading"}}</h3>
            <p class="sa-licensed__hint">
              {{i18n "sysaru_app.admin.licensed.activate_hint"}}
            </p>
            <input
              type="text"
              class="sa-licensed__input"
              value={{c.keyInput}}
              placeholder={{i18n "sysaru_app.admin.licensed.key_placeholder"}}
              {{on "input" c.updateKey}}
            />
            <div class="sa-licensed__actions">
              <button
                type="button"
                class="btn btn-primary"
                disabled={{c.loading}}
                {{on "click" c.activate}}
              >{{i18n "sysaru_app.admin.licensed.activate"}}</button>
              <button
                type="button"
                class="btn btn-default"
                disabled={{c.loading}}
                {{on "click" c.recheck}}
              >{{i18n "sysaru_app.admin.licensed.recheck"}}</button>
              <button
                type="button"
                class="btn btn-danger"
                disabled={{c.loading}}
                {{on "click" c.reset}}
              >{{i18n "sysaru_app.admin.licensed.reset"}}</button>
            </div>
          </div>
        {{/let}}
      </:content>
    </SaPageLayout>
  </template>
}
