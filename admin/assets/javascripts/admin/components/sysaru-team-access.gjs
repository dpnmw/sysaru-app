import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { eq } from "truth-helpers";
import { i18n } from "discourse-i18n";
import SaPageLayout from "./sa-page-layout";

function formatDate(iso) {
  if (!iso) {
    return "—";
  }
  const d = new Date(iso);
  return isNaN(d.getTime()) ? "—" : d.toLocaleDateString();
}

function statusLabel(member) {
  if (member.status !== "active") {
    return i18n("sysaru_app.admin.team_access.status_revoked");
  }
  return member.claimedAt || member.claimed_at
    ? i18n("sysaru_app.admin.team_access.status_claimed")
    : i18n("sysaru_app.admin.team_access.status_invited");
}

export default class SysaruTeamAccess extends Component {
  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.team_access.title"
      @descriptionLabel="sysaru_app.admin.team_access.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M40-160v-112q0-34 17.5-62.5T104-378q62-31 126-46.5T360-440q66 0 130 15.5T616-378q29 15 46.5 43.5T680-272v112H40Zm720 0v-120q0-44-24.5-84.5T666-434q51 6 96 20.5t84 35.5q36 20 55 44.5t19 53.5v120H760ZM360-480q-66 0-113-47t-47-113q0-66 47-113t113-47q66 0 113 47t47 113q0 66-47 113t-113 47Zm400-160q0 66-47 113t-113 47q-11 0-28-2.5t-28-5.5q27-32 41.5-71t14.5-81q0-42-14.5-81T544-792q14-5 28-6.5t28-1.5q66 0 113 47t47 113Z" />
        </svg>
      </:icon>
      <:content>
        {{#let @controller as |c|}}
          {{#if c.activated}}
            {{! ── Active: TeamID + seats + member management ── }}
            <div class="sa-team__card">
              <h3>{{i18n "sysaru_app.admin.team_access.team_id"}}</h3>
              <div class="sa-team__id-row">
                <code class="sa-team__id">{{c.data.team_id}}</code>
                <button
                  type="button"
                  class="btn btn-default btn-small"
                  {{on "click" c.copyTeamId}}
                >{{i18n "sysaru_app.admin.team_access.copy"}}</button>
              </div>
              <p class="sa-team__hint">
                {{i18n "sysaru_app.admin.team_access.team_id_hint"}}
              </p>
              <div class="sa-team__meta">
                <span>{{i18n "sysaru_app.admin.team_access.plan"}}:
                  <strong>{{c.data.group}}</strong></span>
                <span>{{i18n "sysaru_app.admin.team_access.seats"}}:
                  <strong>{{c.seatsUsed}} / {{c.seatLimit}}</strong></span>
                <span>{{i18n "sysaru_app.admin.team_access.expires"}}:
                  <strong>{{formatDate c.data.expires_at}}</strong></span>
              </div>
            </div>

            <div class="sa-team__card">
              <h3>{{i18n "sysaru_app.admin.team_access.members"}}</h3>
              {{#if c.data.members_error}}
                <p class="sa-team__error">
                  {{i18n "sysaru_app.admin.team_access.members_unavailable"}}
                </p>
              {{else}}
                <table class="sa-team__table">
                  <thead>
                    <tr>
                      <th>{{i18n "sysaru_app.admin.team_access.email"}}</th>
                      <th>{{i18n "sysaru_app.admin.team_access.status"}}</th>
                      <th>{{i18n "sysaru_app.admin.team_access.last_login"}}</th>
                      <th></th>
                    </tr>
                  </thead>
                  <tbody>
                    {{#each c.members as |member|}}
                      <tr>
                        <td>{{member.email}}</td>
                        <td>{{statusLabel member}}</td>
                        <td>{{formatDate member.lastLoginAt}}</td>
                        <td>
                          {{#if (eq member.status "active")}}
                            <button
                              type="button"
                              class="btn btn-danger btn-small"
                              disabled={{c.busy}}
                              {{on "click" (fn c.removeMember member)}}
                            >{{i18n "sysaru_app.admin.team_access.remove"}}</button>
                          {{/if}}
                        </td>
                      </tr>
                    {{else}}
                      <tr>
                        <td colspan="4">{{i18n
                            "sysaru_app.admin.team_access.no_members"
                          }}</td>
                      </tr>
                    {{/each}}
                  </tbody>
                </table>

                {{#if c.seatsFull}}
                  <p class="sa-team__hint">
                    {{i18n "sysaru_app.admin.team_access.seats_full"}}
                  </p>
                {{else}}
                  <div class="sa-team__add-row">
                    <input
                      type="email"
                      value={{c.newMemberEmail}}
                      placeholder={{i18n
                        "sysaru_app.admin.team_access.email_placeholder"
                      }}
                      {{on "input" c.updateNewMemberEmail}}
                    />
                    <button
                      type="button"
                      class="btn btn-primary"
                      disabled={{c.busy}}
                      {{on "click" c.addMember}}
                    >{{i18n "sysaru_app.admin.team_access.add_member"}}</button>
                  </div>
                  <p class="sa-team__hint">
                    {{i18n "sysaru_app.admin.team_access.add_member_hint"}}
                  </p>
                {{/if}}
              {{/if}}
            </div>
          {{else}}
            {{! ── Not purchased / not activated ── }}
            <div class="sa-team__card">
              <h3>{{i18n "sysaru_app.admin.team_access.pitch_title"}}</h3>
              <p>{{i18n "sysaru_app.admin.team_access.pitch_body"}}</p>
              {{#if c.data.purchase_url}}
                <a
                  class="btn btn-primary"
                  href={{c.data.purchase_url}}
                  target="_blank"
                  rel="noopener noreferrer"
                >{{i18n "sysaru_app.admin.team_access.purchase"}}</a>
              {{/if}}
            </div>

            <div class="sa-team__card">
              <h3>{{i18n "sysaru_app.admin.team_access.have_key"}}</h3>
              <p class="sa-team__hint">
                {{i18n "sysaru_app.admin.team_access.have_key_hint"}}
              </p>
              <div class="sa-team__add-row">
                <input
                  type="text"
                  value={{c.licenseKeyInput}}
                  placeholder={{i18n
                    "sysaru_app.admin.team_access.license_placeholder"
                  }}
                  {{on "input" c.updateLicenseKey}}
                />
                <button
                  type="button"
                  class="btn btn-primary"
                  disabled={{c.busy}}
                  {{on "click" c.activate}}
                >{{i18n "sysaru_app.admin.team_access.activate"}}</button>
              </div>
            </div>
          {{/if}}
        {{/let}}
      </:content>
    </SaPageLayout>
  </template>
}
