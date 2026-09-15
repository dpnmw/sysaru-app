import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { eq } from "discourse/truth-helpers";
import SaPageLayout from "./sa-page-layout";

const fmt = (n) => (typeof n === "number" ? n.toLocaleString() : "0");
const pct = (n) => (typeof n === "number" ? `${n}%` : "No data");

export default class SysaruAnalytics extends Component {
  <template>
    <SaPageLayout
      @titleLabel="sysaru_app.admin.analytics.title"
      @descriptionLabel="sysaru_app.admin.analytics.description"
    >
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M120-120v-80l80-80v160h-80Zm160 0v-240l80-80v320h-80Zm160 0v-320l80 81v239h-80Zm160 0v-239l80-80v319h-80Zm160 0v-400l80-80v480h-80ZM120-327v-113l280-280 160 160 280-280v113L560-447 400-607 120-327Z" />
        </svg>
      </:icon>
      <:content>
        <div class="sa-an-toolbar">
          <div class="sa-an-range" role="group" aria-label="Date range">
            {{#each @controller.ranges as |days|}}
              <button
                type="button"
                class="sa-an-range__btn {{if (eq days @controller.days) 'is-active'}}"
                aria-pressed={{if (eq days @controller.days) "true" "false"}}
                disabled={{@controller.isLoading}}
                {{on "click" (fn @controller.setRange days)}}
              >{{days}} days</button>
            {{/each}}
          </div>
          {{#if @controller.trackingNote}}
            <span class="sa-an-note">{{@controller.trackingNote}}</span>
          {{/if}}
        </div>

        {{! ── At a Glance ── }}
        <div class="sa-card sa-card--branding">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">At a Glance</h3>
            <p class="sa-card__description">Members who used the app, counted from their app sessions.</p>
            <div class="sa-an-tiles">
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">Active today</span>
                <span class="sa-an-tile__value">{{fmt @controller.glance.active_today}}</span>
                <span class="sa-an-tile__detail">
                  {{#if @controller.todayDelta}}
                    <b class={{if @controller.todayDelta.up "is-up" "is-down"}}>{{@controller.todayDelta.text}}</b>
                    vs same day last week
                  {{else}}
                    Since midnight
                  {{/if}}
                </span>
              </div>
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">Active this week</span>
                <span class="sa-an-tile__value">{{fmt @controller.glance.active_7d}}</span>
                <span class="sa-an-tile__detail">Last 7 days</span>
              </div>
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">Active this month</span>
                <span class="sa-an-tile__value">{{fmt @controller.glance.active_30d}}</span>
                <span class="sa-an-tile__detail">Last 30 days</span>
              </div>
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">Share of active members</span>
                <span class="sa-an-tile__value">{{pct @controller.glance.share_percent}}</span>
                <span class="sa-an-tile__detail">
                  {{fmt @controller.glance.active_30d}} of {{fmt @controller.glance.members_active_30d}} used the app
                </span>
              </div>
            </div>
          </div>
        </div>

        {{! ── Growth ── }}
        <div class="sa-card sa-card--community">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">Growth</h3>
            <p class="sa-card__description">New app sign-ins and the members who keep coming back.</p>
            <div class="sa-an-two">
              <div class="sa-an-chart">
                <span class="sa-an-sub">Active app users per day</span>
                <span class="sa-an-subdesc">Members with an app session that day</span>
                {{#if @controller.hasActiveHistory}}
                  {{@controller.activeChart}}
                {{else}}
                  <p class="sa-an-empty">Daily history fills in from today, recorded every 10 minutes.</p>
                {{/if}}
              </div>
              <div class="sa-an-chart">
                <span class="sa-an-sub">New app sign-ins per day</span>
                <span class="sa-an-subdesc">{{fmt @controller.growth.sign_ins_total}} in the last {{@controller.days}} days</span>
                {{@controller.signInChart}}
              </div>
            </div>
            <div class="sa-an-kv">
              <span>Still active 30 days after first signing in</span>
              <span>{{pct @controller.growth.retention.percent}}</span>
            </div>
            <div class="sa-an-kv">
              <span>Signed out of the app</span>
              <span>{{fmt @controller.growth.sign_outs}}</span>
            </div>
          </div>
        </div>

        {{! ── Push ── }}
        <div class="sa-card sa-card--features">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">Push</h3>
            <p class="sa-card__description">Registered devices, how many app users get alerts, and what was sent.</p>
            <div class="sa-an-two">
              <div>
                <span class="sa-an-sub">Devices by platform</span>
                <span class="sa-an-subdesc">{{fmt @controller.devices.total}} registered</span>
                <div class="sa-an-split" aria-hidden="true">
                  <span class="sa-an-split__ios" style={{@controller.devices.iosStyle}}></span>
                  <span class="sa-an-split__android" style={{@controller.devices.androidStyle}}></span>
                  <span class="sa-an-split__macos" style={{@controller.devices.macosStyle}}></span>
                </div>
                <div class="sa-an-legend">
                  <span><i class="sa-an-split__ios"></i>iOS {{fmt @controller.devices.ios}}</span>
                  <span><i class="sa-an-split__android"></i>Android {{fmt @controller.devices.android}}</span>
                  <span><i class="sa-an-split__macos"></i>macOS {{fmt @controller.devices.macos}}</span>
                </div>
                <div class="sa-an-ring">
                  <svg viewBox="0 0 96 96" aria-hidden="true">
                    <circle class="sa-an-ring__track" cx="48" cy="48" r="38" />
                    <circle class="sa-an-ring__fill sa-an-ring__fill--push" cx="48" cy="48" r="38" stroke-dasharray={{@controller.reachDash}} transform="rotate(-90 48 48)" />
                  </svg>
                  <div>
                    <span class="sa-an-ring__value">{{pct @controller.push.reach.percent}}</span>
                    <span class="sa-an-subdesc">push reach, {{fmt @controller.push.reach.with_push}} of {{fmt @controller.push.reach.active}} active app users have alerts on</span>
                  </div>
                </div>
              </div>
              <div>
                <span class="sa-an-sub">Alerts sent by type</span>
                <span class="sa-an-subdesc">
                  {{fmt @controller.push.sent}} in the last {{@controller.days}} days{{#if @controller.push.failed_percent}}, {{@controller.push.failed_percent}}% failed{{/if}}
                </span>
                {{#if @controller.pushRows.length}}
                  <div class="sa-an-rows">
                    {{#each @controller.pushRows as |row|}}
                      <div class="sa-an-hrow">
                        <span>{{row.label}}</span>
                        <span class="sa-an-hrow__track"><span class="sa-an-hrow__fill sa-an-hrow__fill--push" style={{row.style}}></span></span>
                        <span class="sa-an-hrow__n">{{fmt row.value}}</span>
                      </div>
                    {{/each}}
                  </div>
                {{else}}
                  <p class="sa-an-empty">No alerts sent in this range.</p>
                {{/if}}
                <div class="sa-an-kv">
                  <span>Dead device tokens removed</span>
                  <span>{{fmt @controller.push.tokens_removed}}</span>
                </div>
              </div>
            </div>
          </div>
        </div>

        {{! ── Engagement ── }}
        <div class="sa-card sa-card--playground">
          <div class="sa-card__body">
            <h3 class="sa-card__heading">Engagement</h3>
            <p class="sa-card__description">Posting and feature use from the app, as daily totals only.</p>
            <div class="sa-an-two">
              <div>
                <span class="sa-an-sub">Posts made from the app</span>
                <div class="sa-an-ring">
                  <svg viewBox="0 0 96 96" aria-hidden="true">
                    <circle class="sa-an-ring__track" cx="48" cy="48" r="38" />
                    <circle class="sa-an-ring__fill sa-an-ring__fill--posts" cx="48" cy="48" r="38" stroke-dasharray={{@controller.postsDash}} transform="rotate(-90 48 48)" />
                  </svg>
                  <div>
                    <span class="sa-an-ring__value">{{pct @controller.engagement.posts_percent}}</span>
                    <span class="sa-an-subdesc">{{fmt @controller.engagement.posts_from_app}} of {{fmt @controller.engagement.posts_total}} new posts and replies</span>
                  </div>
                </div>
              </div>
              <div>
                <span class="sa-an-sub">Feature use</span>
                <span class="sa-an-subdesc">Requests from the app in the last {{@controller.days}} days</span>
                <div class="sa-an-rows">
                  {{#each @controller.featureRows as |row|}}
                    <div class="sa-an-hrow">
                      <span>{{row.label}}</span>
                      <span class="sa-an-hrow__track"><span class="sa-an-hrow__fill sa-an-hrow__fill--posts" style={{row.style}}></span></span>
                      <span class="sa-an-hrow__n">{{fmt row.value}}</span>
                    </div>
                  {{/each}}
                </div>
              </div>
            </div>
          </div>
        </div>

        {{! ── Landing Page, when Sysaru Web is installed ── }}
        {{#if @controller.landing.installed}}
          <div class="sa-card sa-card--legal">
            <div class="sa-card__body">
              <h3 class="sa-card__heading">Landing Page</h3>
              <p class="sa-card__description">Whether the Sysaru Web landing page brings people to the app.</p>
              <div class="sa-an-tiles">
                <div class="sa-an-tile">
                  <span class="sa-an-tile__label">Page views</span>
                  <span class="sa-an-tile__value">{{fmt @controller.landing.views}}</span>
                  <span class="sa-an-tile__detail">Visitors, not crawlers</span>
                </div>
                <div class="sa-an-tile">
                  <span class="sa-an-tile__label">App badge clicks</span>
                  <span class="sa-an-tile__value">{{fmt @controller.landing.clicks}}</span>
                  <span class="sa-an-tile__detail">App Store and Google Play</span>
                </div>
                <div class="sa-an-tile">
                  <span class="sa-an-tile__label">Click rate</span>
                  <span class="sa-an-tile__value">{{pct @controller.landing.click_percent}}</span>
                  <span class="sa-an-tile__detail">Clicks per view</span>
                </div>
                <div class="sa-an-tile">
                  <span class="sa-an-tile__label">New app sign-ins</span>
                  <span class="sa-an-tile__value">{{fmt @controller.growth.sign_ins_total}}</span>
                  <span class="sa-an-tile__detail">Same period</span>
                </div>
              </div>
              <a class="sa-an-link" href="/admin/reports">Open Discourse reports for site traffic</a>
            </div>
          </div>
        {{/if}}
      </:content>
    </SaPageLayout>
  </template>
}
