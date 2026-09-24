import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import getURL from "discourse/lib/get-url";
import { eq } from "discourse/truth-helpers";
import { i18n } from "discourse-i18n";
import SaPageLayout from "./sa-page-layout";

const fmt = (n) => (typeof n === "number" ? n.toLocaleString() : "0");
const pct = (n) =>
  typeof n === "number" ? `${n}%` : i18n("sysaru_app.admin.analytics.no_data");

export default <template>
  <SaPageLayout
    @titleLabel="sysaru_app.admin.analytics.title"
    @descriptionLabel="sysaru_app.admin.analytics.description"
  >
    <:icon>
      <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
        <path
          d="M120-120v-80l80-80v160h-80Zm160 0v-240l80-80v320h-80Zm160 0v-320l80 81v239h-80Zm160 0v-239l80-80v319h-80Zm160 0v-400l80-80v480h-80ZM120-327v-113l280-280 160 160 280-280v113L560-447 400-607 120-327Z"
        />
      </svg>
    </:icon>
    <:content>
      <div class="sa-an-toolbar">
        <div
          class="sa-an-range"
          role="group"
          aria-label={{i18n "sysaru_app.admin.analytics.range_label"}}
        >
          {{#each @controller.ranges as |days|}}
            <button
              type="button"
              class="sa-an-range__btn
                {{if (eq days @controller.days) 'is-active'}}"
              aria-pressed={{if (eq days @controller.days) "true" "false"}}
              disabled={{@controller.isLoading}}
              {{on "click" (fn @controller.setRange days)}}
            >{{i18n
                "sysaru_app.admin.analytics.range_days"
                count=days
              }}</button>
          {{/each}}
        </div>
        {{#if @controller.trackingNote}}
          <span class="sa-an-note">{{@controller.trackingNote}}</span>
        {{/if}}
      </div>

      {{! ── At a Glance ── }}
      <div class="sa-card sa-card--branding">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">{{i18n
              "sysaru_app.admin.analytics.glance.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.analytics.glance.description"
            }}</p>
          <div class="sa-an-tiles">
            <div class="sa-an-tile">
              <span class="sa-an-tile__label">{{i18n
                  "sysaru_app.admin.analytics.glance.active_today"
                }}</span>
              <span class="sa-an-tile__value">{{fmt
                  @controller.glance.active_today
                }}</span>
              <span class="sa-an-tile__detail">
                {{#if @controller.todayDelta}}
                  <b
                    class={{if @controller.todayDelta.up "is-up" "is-down"}}
                  >{{@controller.todayDelta.text}}</b>
                  {{i18n "sysaru_app.admin.analytics.glance.vs_last_week"}}
                {{else}}
                  {{i18n "sysaru_app.admin.analytics.glance.since_midnight"}}
                {{/if}}
              </span>
            </div>
            <div class="sa-an-tile">
              <span class="sa-an-tile__label">{{i18n
                  "sysaru_app.admin.analytics.glance.active_week"
                }}</span>
              <span class="sa-an-tile__value">{{fmt
                  @controller.glance.active_7d
                }}</span>
              <span class="sa-an-tile__detail">{{i18n
                  "sysaru_app.admin.analytics.glance.last_7"
                }}</span>
            </div>
            <div class="sa-an-tile">
              <span class="sa-an-tile__label">{{i18n
                  "sysaru_app.admin.analytics.glance.active_month"
                }}</span>
              <span class="sa-an-tile__value">{{fmt
                  @controller.glance.active_30d
                }}</span>
              <span class="sa-an-tile__detail">{{i18n
                  "sysaru_app.admin.analytics.glance.last_30"
                }}</span>
            </div>
            <div class="sa-an-tile">
              <span class="sa-an-tile__label">{{i18n
                  "sysaru_app.admin.analytics.glance.share"
                }}</span>
              <span class="sa-an-tile__value">{{pct
                  @controller.glance.share_percent
                }}</span>
              <span class="sa-an-tile__detail">
                {{i18n
                  "sysaru_app.admin.analytics.glance.share_detail"
                  used=(fmt @controller.glance.active_30d)
                  total=(fmt @controller.glance.members_active_30d)
                }}
              </span>
            </div>
          </div>
        </div>
      </div>

      {{! ── Growth ── }}
      <div class="sa-card sa-card--community">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">{{i18n
              "sysaru_app.admin.analytics.growth.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.analytics.growth.description"
            }}</p>
          <div class="sa-an-two">
            <div class="sa-an-chart">
              <span class="sa-an-sub">{{i18n
                  "sysaru_app.admin.analytics.growth.active_per_day"
                }}</span>
              <span class="sa-an-subdesc">{{i18n
                  "sysaru_app.admin.analytics.growth.active_per_day_desc"
                }}</span>
              {{#if @controller.hasActiveHistory}}
                {{@controller.activeChart}}
              {{else}}
                <p class="sa-an-empty">{{i18n
                    "sysaru_app.admin.analytics.growth.empty_history"
                  }}</p>
              {{/if}}
            </div>
            <div class="sa-an-chart">
              <span class="sa-an-sub">{{i18n
                  "sysaru_app.admin.analytics.growth.signins_per_day"
                }}</span>
              <span class="sa-an-subdesc">{{i18n
                  "sysaru_app.admin.analytics.growth.signins_total"
                  count=(fmt @controller.growth.sign_ins_total)
                  days=@controller.days
                }}</span>
              {{@controller.signInChart}}
            </div>
          </div>
          <div class="sa-an-kv">
            <span>{{i18n "sysaru_app.admin.analytics.growth.retention"}}</span>
            <span>{{pct @controller.growth.retention.percent}}</span>
          </div>
          <div class="sa-an-kv">
            <span>{{i18n "sysaru_app.admin.analytics.growth.sign_outs"}}</span>
            <span>{{fmt @controller.growth.sign_outs}}</span>
          </div>
        </div>
      </div>

      {{! ── Push ── }}
      <div class="sa-card sa-card--features">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">{{i18n
              "sysaru_app.admin.analytics.push.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.analytics.push.description"
            }}</p>
          <div class="sa-an-two">
            <div>
              <span class="sa-an-sub">{{i18n
                  "sysaru_app.admin.analytics.push.devices_by_platform"
                }}</span>
              <span class="sa-an-subdesc">{{i18n
                  "sysaru_app.admin.analytics.push.devices_registered"
                  count=(fmt @controller.devices.total)
                }}</span>
              <div class="sa-an-split" aria-hidden="true">
                <span
                  class="sa-an-split__ios"
                  style={{@controller.devices.iosStyle}}
                ></span>
                <span
                  class="sa-an-split__android"
                  style={{@controller.devices.androidStyle}}
                ></span>
                <span
                  class="sa-an-split__macos"
                  style={{@controller.devices.macosStyle}}
                ></span>
              </div>
              <div class="sa-an-legend">
                <span><i class="sa-an-split__ios"></i>iOS
                  {{fmt @controller.devices.ios}}</span>
                <span><i class="sa-an-split__android"></i>Android
                  {{fmt @controller.devices.android}}</span>
                <span><i class="sa-an-split__macos"></i>macOS
                  {{fmt @controller.devices.macos}}</span>
              </div>
              <div class="sa-an-ring">
                <svg viewBox="0 0 96 96" aria-hidden="true">
                  <circle class="sa-an-ring__track" cx="48" cy="48" r="38" />
                  <circle
                    class="sa-an-ring__fill sa-an-ring__fill--push"
                    cx="48"
                    cy="48"
                    r="38"
                    stroke-dasharray={{@controller.reachDash}}
                    transform="rotate(-90 48 48)"
                  />
                </svg>
                <div>
                  <span class="sa-an-ring__value">{{pct
                      @controller.push.reach.percent
                    }}</span>
                  <span class="sa-an-subdesc">{{i18n
                      "sysaru_app.admin.analytics.push.reach_detail"
                      with=(fmt @controller.push.reach.with_push)
                      active=(fmt @controller.push.reach.active)
                    }}</span>
                </div>
              </div>
            </div>
            <div>
              <span class="sa-an-sub">{{i18n
                  "sysaru_app.admin.analytics.push.alerts_by_type"
                }}</span>
              <span class="sa-an-subdesc">
                {{i18n
                  "sysaru_app.admin.analytics.push.alerts_sent"
                  count=(fmt @controller.push.sent)
                  days=@controller.days
                }}{{#if @controller.push.failed_percent}}{{i18n
                    "sysaru_app.admin.analytics.push.alerts_failed"
                    percent=@controller.push.failed_percent
                  }}{{/if}}
              </span>
              {{#if @controller.pushRows.length}}
                <div class="sa-an-rows">
                  {{#each @controller.pushRows as |row|}}
                    <div class="sa-an-hrow">
                      <span>{{row.label}}</span>
                      <span class="sa-an-hrow__track"><span
                          class="sa-an-hrow__fill sa-an-hrow__fill--push"
                          style={{row.style}}
                        ></span></span>
                      <span class="sa-an-hrow__n">{{fmt row.value}}</span>
                    </div>
                  {{/each}}
                </div>
              {{else}}
                <p class="sa-an-empty">{{i18n
                    "sysaru_app.admin.analytics.push.no_alerts"
                  }}</p>
              {{/if}}
              <div class="sa-an-kv">
                <span>{{i18n
                    "sysaru_app.admin.analytics.push.tokens_removed"
                  }}</span>
                <span>{{fmt @controller.push.tokens_removed}}</span>
              </div>
            </div>
          </div>
        </div>
      </div>

      {{! ── Engagement ── }}
      <div class="sa-card sa-card--playground">
        <div class="sa-card__body">
          <h3 class="sa-card__heading">{{i18n
              "sysaru_app.admin.analytics.engagement.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.analytics.engagement.description"
            }}</p>
          <div class="sa-an-two">
            <div>
              <span class="sa-an-sub">{{i18n
                  "sysaru_app.admin.analytics.engagement.posts_from_app"
                }}</span>
              <div class="sa-an-ring">
                <svg viewBox="0 0 96 96" aria-hidden="true">
                  <circle class="sa-an-ring__track" cx="48" cy="48" r="38" />
                  <circle
                    class="sa-an-ring__fill sa-an-ring__fill--posts"
                    cx="48"
                    cy="48"
                    r="38"
                    stroke-dasharray={{@controller.postsDash}}
                    transform="rotate(-90 48 48)"
                  />
                </svg>
                <div>
                  <span class="sa-an-ring__value">{{pct
                      @controller.engagement.posts_percent
                    }}</span>
                  <span class="sa-an-subdesc">{{i18n
                      "sysaru_app.admin.analytics.engagement.posts_detail"
                      from=(fmt @controller.engagement.posts_from_app)
                      total=(fmt @controller.engagement.posts_total)
                    }}</span>
                </div>
              </div>
            </div>
            <div>
              <span class="sa-an-sub">{{i18n
                  "sysaru_app.admin.analytics.engagement.feature_use"
                }}</span>
              <span class="sa-an-subdesc">{{i18n
                  "sysaru_app.admin.analytics.engagement.feature_desc"
                  days=@controller.days
                }}</span>
              <div class="sa-an-rows">
                {{#each @controller.featureRows as |row|}}
                  <div class="sa-an-hrow">
                    <span>{{row.label}}</span>
                    <span class="sa-an-hrow__track"><span
                        class="sa-an-hrow__fill sa-an-hrow__fill--posts"
                        style={{row.style}}
                      ></span></span>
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
            <h3 class="sa-card__heading">{{i18n
                "sysaru_app.admin.analytics.landing.title"
              }}</h3>
            <p class="sa-card__description">{{i18n
                "sysaru_app.admin.analytics.landing.description"
              }}</p>
            <div class="sa-an-tiles">
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">{{i18n
                    "sysaru_app.admin.analytics.landing.views"
                  }}</span>
                <span class="sa-an-tile__value">{{fmt
                    @controller.landing.views
                  }}</span>
                <span class="sa-an-tile__detail">{{i18n
                    "sysaru_app.admin.analytics.landing.views_detail"
                  }}</span>
              </div>
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">{{i18n
                    "sysaru_app.admin.analytics.landing.clicks"
                  }}</span>
                <span class="sa-an-tile__value">{{fmt
                    @controller.landing.clicks
                  }}</span>
                <span class="sa-an-tile__detail">{{i18n
                    "sysaru_app.admin.analytics.landing.clicks_detail"
                  }}</span>
              </div>
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">{{i18n
                    "sysaru_app.admin.analytics.landing.click_rate"
                  }}</span>
                <span class="sa-an-tile__value">{{pct
                    @controller.landing.click_percent
                  }}</span>
                <span class="sa-an-tile__detail">{{i18n
                    "sysaru_app.admin.analytics.landing.click_rate_detail"
                  }}</span>
              </div>
              <div class="sa-an-tile">
                <span class="sa-an-tile__label">{{i18n
                    "sysaru_app.admin.analytics.landing.signins"
                  }}</span>
                <span class="sa-an-tile__value">{{fmt
                    @controller.growth.sign_ins_total
                  }}</span>
                <span class="sa-an-tile__detail">{{i18n
                    "sysaru_app.admin.analytics.landing.signins_detail"
                  }}</span>
              </div>
            </div>
            <a class="sa-an-link" href={{getURL "/admin/reports"}}>{{i18n
                "sysaru_app.admin.analytics.landing.reports_link"
              }}</a>
          </div>
        </div>
      {{/if}}
    </:content>
  </SaPageLayout>
</template>
