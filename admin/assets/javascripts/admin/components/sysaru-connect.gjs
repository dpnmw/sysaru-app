import Component from "@glimmer/component";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import { i18n } from "discourse-i18n";
import { eq } from "discourse/truth-helpers";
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

        {{! ── Listing action + live status ── }}
        <div class="sa-card sa-card--community">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="M440-280H280q-83 0-141.5-58.5T80-480q0-83 58.5-141.5T280-680h160v80H280q-50 0-85 35t-35 85q0 50 35 85t85 35h160v80ZM320-440v-80h320v80H320Zm200 160v-80h160q50 0 85-35t35-85q0-50-35-85t-85-35H520v-80h160q83 0 141.5 58.5T880-480q0 83-58.5 141.5T680-280H520Z" /></svg>
              </span>
              Forum Directory
            </h3>
            <p class="sa-card__description">
              List this community in the Sysaru app's Explore directory, where app
              users browse and join forums. Listing is one click and self-served,
              confirmed automatically through your own domain, with no manual
              review. You can remove it again at any time.
            </p>

            <div class="sa-connect__status-row">
              <span
                class="sa-connect__badge
                  {{if this.listed 'sa-connect__badge--on' 'sa-connect__badge--off'}}"
              >
                {{#if this.listed}}
                  ✓ Listed
                {{else}}
                  Not listed
                {{/if}}
              </span>
              <span class="sa-connect__status-text">
                {{#if this.listed}}
                  {{i18n "sysaru_app.admin.connect.status_listed"}}
                {{else}}
                  {{i18n "sysaru_app.admin.connect.status_not_listed"}}
                {{/if}}
              </span>
            </div>

            {{! ── Directory placement (category + location segments) ──
                Sent with the opt-in payload; the app's Explore directory
                groups and filters by them. Changing either while listed
                re-lists automatically so the entry updates in place. }}
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">Category</span>
                <span class="sa-row__desc">The Explore segment this community belongs to.</span>
              </div>
              <div class="sa-row__control">
                <select
                  class="sa-field__select"
                  {{on "change" this.args.controller.setCategory}}
                >
                  {{#each this.args.controller.categoryChoices as |opt|}}
                    <option value={{opt.id}} selected={{eq this.args.controller.category opt.id}}>{{opt.name}}</option>
                  {{/each}}
                </select>
              </div>
            </div>
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">Region</span>
                <span class="sa-row__desc">The region this community serves, for the directory's regional segments. Worldwide communities keep Global.</span>
              </div>
              <div class="sa-row__control">
                <select
                  class="sa-field__select"
                  {{on "change" this.args.controller.setLocation}}
                >
                  {{#each this.args.controller.locationChoices as |opt|}}
                    <option value={{opt.id}} selected={{eq this.args.controller.location opt.id}}>{{opt.name}}</option>
                  {{/each}}
                </select>
              </div>
            </div>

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

        {{! ── Why get listed (enticement) ── }}
        <div class="sa-card sa-card--premium">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">
              <span class="sa-card__heading-icon">
                <svg viewBox="0 -960 960 960"><path d="m354-287 126-76 126 77-33-144 111-96-146-13-58-136-58 135-146 13 111 97-33 143ZM233-120l65-281L80-590l288-25 112-265 112 265 288 25-218 189 65 281-247-149-247 149Z" /></svg>
              </span>
              Why get listed
            </h3>
            <p class="sa-card__description">
              Getting listed puts your community in front of every Sysaru app user
              and signals that it is the real, official forum.
            </p>

            <h4 class="sa-detail-subhead">What you get</h4>
            {{! Check marks, not the row dots: these are benefits you get, and
                the glyph is the app's own CheckCircle. }}
            <div class="sa-fields sa-fields--checks">
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title"><svg class="sa-row__check" viewBox="0 0 28 28"><path d="M11.648 19.852l10.5-10.5-1.641-1.695-8.859 8.859-4.156-4.156-1.641 1.641zM14 2.352q4.813 0 8.23 3.418t3.418 8.23-3.418 8.23-8.23 3.418-8.23-3.418-3.418-8.23 3.418-8.23 8.23-3.418z" /></svg>Discovered in Explore</span>
                  <span class="sa-row__desc">Your forum appears in the app's
                    Explore directory, where users browse communities to join.
                    A steady source of new members you do not have to chase.</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title"><svg class="sa-row__check" viewBox="0 0 28 28"><path d="M11.648 19.852l10.5-10.5-1.641-1.695-8.859 8.859-4.156-4.156-1.641 1.641zM14 2.352q4.813 0 8.23 3.418t3.418 8.23-3.418 8.23-8.23 3.418-8.23-3.418-3.418-8.23 3.418-8.23 8.23-3.418z" /></svg>Verified badge</span>
                  <span class="sa-row__desc">Forums with an active Sysaru licence
                    carry a verified badge across the directory and the in-app
                    forum switcher, which tells users yours is the official,
                    licensed community.</span>
                </div>
              </div>
              <div class="sa-row">
                <div class="sa-row__label">
                  <span class="sa-row__title"><svg class="sa-row__check" viewBox="0 0 28 28"><path d="M11.648 19.852l10.5-10.5-1.641-1.695-8.859 8.859-4.156-4.156-1.641 1.641zM14 2.352q4.813 0 8.23 3.418t3.418 8.23-3.418 8.23-8.23 3.418-8.23-3.418-3.418-8.23 3.418-8.23 8.23-3.418z" /></svg>Instant and reversible</span>
                  <span class="sa-row__desc">One click lists or delists your
                    forum, verified through your own domain. No forms, no
                    waiting, no manual approval, and changes sync to the app
                    automatically.</span>
                </div>
              </div>
            </div>
          </div>
        </div>

      </:content>
    </SaPageLayout>
  </template>
}
