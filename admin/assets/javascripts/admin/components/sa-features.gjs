import { fn, hash } from "@ember/helper";
import { on } from "@ember/modifier";
import { LinkTo } from "@ember/routing";
import CategoryChooser from "discourse/select-kit/components/category-chooser";
import { i18n } from "discourse-i18n";
import SaPageLayout from "./sa-page-layout";

// Per-flag metadata. The label and description are locale KEYS, resolved at
// render, so a flag's wording lives with every other string in the tab.
const FLAG_META = {
  storyCount: {
    labelKey: "sysaru_app.admin.features.flags.story_count.label",
    descKey: "sysaru_app.admin.features.flags.story_count.description",
    type: "select",
    options: ["15", "30"],
  },
};

const HIDDEN_FLAGS = ["showPostParticipants"];

const PAY_LEARN_MORE_URL = "https://sysaru.com/support";

function getMeta(flag) {
  return FLAG_META[flag.config_key] || { type: "text" };
}

function isBooleanFlag(flag) {
  return getMeta(flag).type === "boolean";
}

function isSelectFlag(flag) {
  return getMeta(flag).type === "select";
}

function getOptions(flag) {
  return getMeta(flag).options || [];
}

function isBoolTrue(flag) {
  return flag.config_value === "true";
}

function flagFor(flags, key) {
  return flags.find((f) => f.config_key === key);
}

// Flags with no card of their own. Rendered in a fallback card so a flag
// added server-side still shows up instead of vanishing from the tab.
function otherFlags(flags) {
  return flags.filter(
    (f) => !FLAG_META[f.config_key] && !HIDDEN_FLAGS.includes(f.config_key)
  );
}

function hasOtherFlags(flags) {
  return otherFlags(flags).length > 0;
}

const FlagControl = <template>
  {{#if (isBooleanFlag @flag)}}
    <label class="sa-toggle">
      <input
        type="checkbox"
        checked={{isBoolTrue @flag}}
        {{on "change" (fn @controller.toggleFlag @flag)}}
      />
      <span class="sa-toggle__track"></span>
    </label>
  {{else if (isSelectFlag @flag)}}
    <select
      class="sa-field__select"
      {{on "change" (fn @controller.updateFlagValue @flag)}}
    >
      {{#each (getOptions @flag) as |opt|}}
        <option
          value={{opt}}
          selected={{eq @flag.config_value opt}}
        >{{opt}}</option>
      {{/each}}
    </select>
  {{else}}
    <input
      type="text"
      value={{@flag.config_value}}
      class="sa-field__input"
      style="max-width: 200px;"
      {{on "input" (fn @controller.updateFlagValue @flag)}}
    />
  {{/if}}
</template>;

export default <template>
  <SaPageLayout
    @titleLabel="sysaru_app.admin.features.title"
    @descriptionLabel="sysaru_app.admin.features.description"
  >
    <:icon>
      <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
        <path
          d="M446.67-120v-280L249.33-202.33l-47-47L400-446.67H120v-66.66h280.67l-198.34-198 47-47 197.34 197.66V-840h66.66v280l198-198.33 47 47-198.33 198h280v66.66H560.67l197.66 197.34-47 47-198-198.34V-120h-66.66Z"
        />
      </svg>
    </:icon>
    <:content>

      <div class="sa-card sa-card--community sa-home-slider">
        <div class="sa-card__body">
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg
                viewBox="0 -960 960 960"
              ><path
                  d="M200-120q-33 0-56.5-23.5T120-200v-560q0-33 23.5-56.5T200-840h560q33 0 56.5 23.5T840-760v560q0 33-23.5 56.5T760-120H200Zm0-80h560v-560H200v560Zm40-80h480L570-480 450-320l-90-120-120 160Zm-40 80v-560 560Z"
                /></svg></span>{{i18n
              "sysaru_app.admin.features.home_slider.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.features.home_slider.description"
            }}</p>

          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.home_slider.show_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.home_slider.show_description"
                  }}</span>
              </div>
              <div class="sa-row__control sa-row__control--auto">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{@controller.homeSlider.enabled}}
                    {{on "change" @controller.toggleHomeSlider}}
                  />
                  <span class="sa-toggle__track"></span>
                </label>
              </div>
            </div>

            <div class="sa-row sa-home-slider__style">
              <span class="sa-row__title" id="sa-home-slider-style">{{i18n
                  "sysaru_app.admin.features.home_slider.style_title"
                }}</span>
              <div
                class="sa-home-slider__tiles"
                role="radiogroup"
                aria-labelledby="sa-home-slider-style"
              >
                {{#each @controller.homeSliderStyles as |option|}}
                  <button
                    type="button"
                    role="radio"
                    aria-checked={{if option.checked "true" "false"}}
                    class="sa-home-slider__tile {{if option.checked "is-on"}}"
                    {{on "click" (fn @controller.setHomeSliderStyle option.value)}}
                  >
                    <span
                      class="sa-home-slider__art sa-home-slider__art--{{option.value}}"
                      aria-hidden="true"
                    ><i></i><i></i><i></i></span>
                    <span class="sa-home-slider__tile-text">
                      <b>{{option.title}}</b>
                      <small>{{option.description}}</small>
                    </span>
                    <span class="sa-home-slider__tick" aria-hidden="true"><svg
                        viewBox="0 -960 960 960"
                      ><path
                          d="M382-240 154-468l57-57 171 171 367-367 57 57-424 424Z"
                        /></svg></span>
                  </button>
                {{/each}}
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.home_slider.category_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.home_slider.category_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <CategoryChooser
                  @value={{@controller.homeSlider.category_id}}
                  @onChange={{@controller.setHomeSliderCategory}}
                  @options={{hash allowUncategorized=false clearable=true}}
                />
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.home_slider.title_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.home_slider.title_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <input
                  type="text"
                  maxlength="60"
                  value={{@controller.homeSlider.title}}
                  class="sa-field__input"
                  {{on "change" @controller.updateHomeSliderTitle}}
                />
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.home_slider.count_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.home_slider.count_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <select
                  class="sa-field__select"
                  {{on "change" @controller.updateHomeSliderCount}}
                >
                  {{#each @controller.homeSliderCounts as |opt|}}
                    <option
                      value={{opt}}
                      selected={{eq @controller.homeSlider.count opt}}
                    >{{opt}}</option>
                  {{/each}}
                </select>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="sa-card sa-card--community sa-related-topics">
        <div class="sa-card__body">
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg
                viewBox="0 -960 960 960"
              ><path
                  d="M280-240q-17 0-28.5-11.5T240-280v-80h520v-360h80q17 0 28.5 11.5T880-680v600L720-240H280ZM80-280v-560q0-17 11.5-28.5T120-880h520q17 0 28.5 11.5T680-840v360q0 17-11.5 28.5T640-440H240L80-280Zm520-240v-280H160v280h440Z"
                /></svg></span>{{i18n
              "sysaru_app.admin.features.related_topics.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.features.related_topics.description"
            }}</p>

          <div class="sa-fields">
            <div class="sa-row sa-home-slider__style">
              <span class="sa-row__title" id="sa-related-topics-source">{{i18n
                  "sysaru_app.admin.features.related_topics.source_title"
                }}</span>
              <div
                class="sa-related-topics__options"
                role="radiogroup"
                aria-labelledby="sa-related-topics-source"
              >
                {{#each @controller.relatedTopicsSources as |option|}}
                  <button
                    type="button"
                    role="radio"
                    aria-checked={{if option.checked "true" "false"}}
                    aria-disabled={{if option.unavailable "true" "false"}}
                    class="sa-related-topics__option
                      {{if option.checked "is-on"}}
                      {{if option.unavailable "is-unavailable"}}"
                    {{on "click" (fn @controller.setRelatedTopicsSource option)}}
                  >
                    <span
                      class="sa-related-topics__radio"
                      aria-hidden="true"
                    ></span>
                    <span class="sa-related-topics__option-text">
                      <b>{{option.title}}</b>
                      <small>{{option.description}}</small>
                    </span>
                  </button>
                {{/each}}
              </div>
            </div>

            <div class="sa-row sa-home-slider__style">
              <span class="sa-row__title" id="sa-related-topics-style">{{i18n
                  "sysaru_app.admin.features.related_topics.style_title"
                }}</span>
              <div
                class="sa-home-slider__tiles"
                role="radiogroup"
                aria-labelledby="sa-related-topics-style"
              >
                {{#each @controller.relatedTopicsStyles as |option|}}
                  <button
                    type="button"
                    role="radio"
                    aria-checked={{if option.checked "true" "false"}}
                    class="sa-home-slider__tile {{if option.checked "is-on"}}"
                    {{on "click" (fn @controller.setRelatedTopicsStyle option.value)}}
                  >
                    <span
                      class="sa-home-slider__art sa-home-slider__art--{{option.value}}"
                      aria-hidden="true"
                    ><i></i><i></i><i></i></span>
                    <span class="sa-home-slider__tile-text">
                      <b>{{option.title}}</b>
                      <small>{{option.description}}</small>
                    </span>
                    <span class="sa-home-slider__tick" aria-hidden="true"><svg
                        viewBox="0 -960 960 960"
                      ><path
                          d="M382-240 154-468l57-57 171 171 367-367 57 57-424 424Z"
                        /></svg></span>
                  </button>
                {{/each}}
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="sa-card sa-card--features sa-membership">
        <div class="sa-card__body">
          <div class="sa-card__header-row">
            <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg
                  viewBox="0 -960 960 960"
                ><path
                    d="m438-338 226-226-57-57-169 169-84-84-57 57 141 141Zm42 258q-139-35-229.5-159.5T160-516v-244l320-120 320 120v244q0 152-90.5 276.5T480-80Zm0-84q104-33 172-132t68-220v-189l-240-90-240 90v189q0 121 68 220t172 132Zm0-316Z"
                  /></svg></span>{{i18n
                "sysaru_app.admin.features.membership.title"
              }}</h3>
            {{#if @controller.payOn}}
              <span class="sa-auth-badge sa-auth-badge--on">{{i18n
                  "sysaru_app.admin.features.membership.pay_on"
                }}</span>
            {{else}}
              <span class="sa-auth-badge sa-auth-badge--none">{{i18n
                  "sysaru_app.admin.features.membership.pay_missing"
                }}</span>
            {{/if}}
          </div>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.features.membership.description"
            }}</p>

          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.membership.profiles_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.membership.profiles_description"
                  }}</span>
              </div>
              <div class="sa-row__control sa-row__control--auto">
                {{#if @controller.payOn}}
                  <label class="sa-toggle">
                    <input
                      type="checkbox"
                      aria-label={{i18n
                        "sysaru_app.admin.features.membership.profiles_title"
                      }}
                      checked={{@controller.membershipInProfiles}}
                      {{on "change" @controller.toggleMembershipInProfiles}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                {{else}}
                  <span class="sa-auth-badge sa-auth-badge--need"><svg
                      viewBox="0 -960 960 960"
                      aria-hidden="true"
                    ><path
                        d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm0-80h480v-400H240v400Zm240-120q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80ZM240-160v-400 400Z"
                      /></svg>{{i18n
                      "sysaru_app.admin.features.membership.needs_pay"
                    }}</span>
                {{/if}}
              </div>
            </div>
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.membership.notice_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.membership.notice_description"
                  }}</span>
              </div>
              <div class="sa-row__control sa-row__control--auto">
                {{#if @controller.payOn}}
                  <label class="sa-toggle">
                    <input
                      type="checkbox"
                      aria-label={{i18n
                        "sysaru_app.admin.features.membership.notice_title"
                      }}
                      checked={{@controller.membersNotice}}
                      {{on "change" @controller.toggleMembersNotice}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                {{else}}
                  <span class="sa-auth-badge sa-auth-badge--need"><svg
                      viewBox="0 -960 960 960"
                      aria-hidden="true"
                    ><path
                        d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm0-80h480v-400H240v400Zm240-120q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80ZM240-160v-400 400Z"
                      /></svg>{{i18n
                      "sysaru_app.admin.features.membership.needs_pay"
                    }}</span>
                {{/if}}
              </div>
            </div>
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.membership.alerts_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.membership.alerts_description"
                  }}</span>
              </div>
              <div class="sa-row__control sa-row__control--auto">
                {{#if @controller.alertsReady}}
                  <label class="sa-toggle">
                    <input
                      type="checkbox"
                      aria-label={{i18n
                        "sysaru_app.admin.features.membership.alerts_title"
                      }}
                      checked={{@controller.membershipAlerts}}
                      {{on "change" @controller.toggleMembershipAlerts}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                {{else if @controller.payOn}}
                  <span class="sa-auth-badge sa-auth-badge--need"><svg
                      viewBox="0 -960 960 960"
                      aria-hidden="true"
                    ><path
                        d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm0-80h480v-400H240v400Zm240-120q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80ZM240-160v-400 400Z"
                      /></svg>{{i18n
                      "sysaru_app.admin.features.membership.needs_push"
                    }}</span>
                {{else}}
                  <span class="sa-auth-badge sa-auth-badge--need"><svg
                      viewBox="0 -960 960 960"
                      aria-hidden="true"
                    ><path
                        d="M240-80q-33 0-56.5-23.5T160-160v-400q0-33 23.5-56.5T240-640h40v-80q0-83 58.5-141.5T480-920q83 0 141.5 58.5T680-720v80h40q33 0 56.5 23.5T800-560v400q0 33-23.5 56.5T720-80H240Zm0-80h480v-400H240v400Zm240-120q33 0 56.5-23.5T560-360q0-33-23.5-56.5T480-440q-33 0-56.5 23.5T400-360q0 33 23.5 56.5T480-280ZM360-640h240v-80q0-50-35-85t-85-35q-50 0-85 35t-35 85v80ZM240-160v-400 400Z"
                      /></svg>{{i18n
                      "sysaru_app.admin.features.membership.needs_pay"
                    }}</span>
                {{/if}}
              </div>
            </div>
          </div>

          <p class="sa-row__notice sa-membership__note">
            <svg viewBox="0 -960 960 960" aria-hidden="true"><path
                d="M478-240q21 0 35.5-14.5T528-290q0-21-14.5-35.5T478-340q-21 0-35.5 14.5T428-290q0 21 14.5 35.5T478-240Zm-36-154h74q0-33 7.5-52t42.5-52q26-26 41-49.5t15-56.5q0-56-41-86t-97-30q-57 0-92.5 30T342-618l66 26q5-18 22.5-39t53.5-21q32 0 48 17.5t16 38.5q0 20-12 37.5T506-526q-44 39-54 59t-10 73Zm38 314q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Zm0-80q134 0 227-93t93-227q0-134-93-227t-227-93q-134 0-227 93t-93 227q0 134 93 227t227 93Zm0-320Z"
              /></svg>
            <span>
              {{#if @controller.alertsReady}}
                {{i18n "sysaru_app.admin.features.membership.note_pay_on"}}
              {{else if @controller.payOn}}
                {{i18n
                  "sysaru_app.admin.features.membership.note_push_missing"
                }}
                <LinkTo @route="adminPlugins.show.sa-notifications">{{i18n
                    "sysaru_app.admin.features.membership.open_notifications"
                  }}</LinkTo>
              {{else}}
                {{i18n "sysaru_app.admin.features.membership.note_pay_missing"}}
                <a
                  href={{PAY_LEARN_MORE_URL}}
                  target="_blank"
                  rel="noopener noreferrer"
                >{{i18n "sysaru_app.admin.features.membership.learn_more"}}</a>
              {{/if}}
            </span>
          </p>
        </div>
      </div>

      {{! ── Story Bar Card ── }}
      {{#let (flagFor @controller.computedFlags "storyCount") as |flag|}}
        {{#if flag}}
          <div class="sa-card sa-card--features">
            <div class="sa-card__body">
              <h3 class="sa-card__heading"><span
                  class="sa-card__heading-icon"
                ><svg viewBox="0 -960 960 960"><path
                      d="M693.33-146.67v-666.66q29.67 0 48.17 17.5t18.5 49.16v533.34q0 31.66-18.5 49.16-18.5 17.5-48.17 17.5ZM146.67-80q-27.5 0-47.09-19.58Q80-119.17 80-146.67v-666.66q0-27.5 19.58-47.09Q119.17-880 146.67-880h386.66q27.5 0 47.09 19.58Q600-840.83 600-813.33v666.66q0 27.5-19.58 47.09Q560.83-80 533.33-80H146.67Zm706.66-134v-531.33q21.67 0 34.17 11.5t12.5 35.16v438q0 23.67-12.5 35.17T853.33-214Zm-706.66 67.33h386.66v-666.66H146.67v666.66Zm0-666.66v666.66-666.66Z"
                    /></svg></span>{{i18n
                  "sysaru_app.admin.features.story_bar.title"
                }}</h3>
              <p class="sa-card__description">{{i18n
                  "sysaru_app.admin.features.story_bar.description"
                }}</p>

              <div class="sa-fields">
                <div class="sa-row">
                  <div class="sa-row__label">
                    <span class="sa-row__title">{{i18n
                        "sysaru_app.admin.features.story_bar.row_title"
                      }}</span>
                    <span class="sa-row__desc">{{i18n
                        "sysaru_app.admin.features.applies_next_launch"
                      }}</span>
                  </div>
                  <div class="sa-row__control">
                    <FlagControl @flag={{flag}} @controller={{@controller}} />
                  </div>
                </div>
              </div>
            </div>
          </div>
        {{/if}}
      {{/let}}

      {{! ── Other Flags Card (only when a flag has no card of its own) ── }}
      {{#if (hasOtherFlags @controller.computedFlags)}}
        <div class="sa-card sa-card--settings">
          <div class="sa-card__body">
            <h3 class="sa-card__heading"><span
                class="sa-card__heading-icon"
              ><svg viewBox="0 -960 960 960"><path
                    d="M160-80v-443.33H80v-233.34h216q-7-11-10.17-23.33-3.16-12.33-3.16-25.33 0-47.78 33.44-81.23Q349.56-920 397.33-920q23.67 0 45.34 9.5 21.66 9.5 37.33 27.17 15.67-18 37.33-27.34Q539-920 562.67-920q47.77 0 81.22 33.44 33.44 33.45 33.44 81.23 0 13-3.33 25.16-3.33 12.17-10 23.5h216v233.34h-80V-80H160Zm368.5-759.55q-13.83 13.79-13.83 34.17 0 20.38 13.78 34.21 13.79 13.84 34.17 13.84 20.38 0 34.21-13.79 13.84-13.79 13.84-34.17 0-20.38-13.79-34.21-13.79-13.83-34.17-13.83-20.38 0-34.21 13.78Zm-179.17 34.17q0 20.38 13.79 34.21 13.79 13.84 34.17 13.84 20.38 0 34.21-13.79 13.83-13.79 13.83-34.17 0-20.38-13.78-34.21-13.79-13.83-34.17-13.83-20.38 0-34.21 13.78-13.84 13.79-13.84 34.17ZM146.67-690v100h300v-100h-300Zm300 543.33v-376.66h-224v376.66h224Zm66.66 0h224v-376.66h-224v376.66Zm300-443.33v-100h-300v100h300Z"
                  /></svg></span>{{i18n
                "sysaru_app.admin.features.other_flags.title"
              }}</h3>
            <p class="sa-card__description">{{i18n
                "sysaru_app.admin.features.applies_next_launch"
              }}</p>

            {{#each (otherFlags @controller.computedFlags) as |flag|}}
              <div class="sa-flag-row">
                <div class="sa-flag-row__info">
                  <span class="sa-flag-row__key">{{getFlagLabel flag}}</span>
                  <span class="sa-flag-row__desc">{{getFlagDesc flag}}</span>
                </div>
                <div class="sa-flag-row__control">
                  <FlagControl @flag={{flag}} @controller={{@controller}} />
                </div>
              </div>
            {{/each}}
          </div>
        </div>
      {{/if}}

      {{! ── Watch Lists Card ── }}
      <div class="sa-card sa-card--branding">
        <div class="sa-card__body">
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg
                viewBox="0 0 512 512"
              ><g transform="matrix(0.1,0,0,-0.1,0,512)"><path
                    d="M2095,5048C1584,4991 1095,4755 730,4390C186,3845 -47,3073 106,2312C159,2044 289,1732 444,1502C757,1034 1235,693 1771,556C1989,500 2106,486 2345,486C2688,486 2855,520 2907,599C2950,663 2930,767 2868,811C2826,841 2778,844 2660,825C2029,725 1377,943 935,1401C692,1653 523,1955 441,2285C290,2888 426,3520 810,3999C1302,4613 2091,4872 2859,4673C3252,4572 3657,4304 3901,3985C4238,3546 4380,2995 4295,2460C4285,2403 4280,2339 4283,2318C4293,2242 4357,2190 4443,2190C4583,2190 4634,2343 4634,2770C4635,3013 4621,3128 4565,3347C4465,3737 4272,4076 3981,4374C3609,4754 3118,4992 2588,5049C2474,5062 2209,5061 2095,5048Z"
                  /><path
                    d="M1837,3820C1730,3793 1627,3709 1582,3612L1555,3555L1555,1995L1582,1938C1661,1770 1849,1683 2025,1735C2069,1747 2235,1846 2660,2112C2976,2310 3252,2488 3273,2508C3331,2564 3374,2659 3378,2743C3381,2782 3377,2837 3371,2867C3354,2942 3290,3032 3221,3079C3086,3171 2110,3776 2063,3797C2004,3824 1897,3835 1837,3820ZM2470,3176C2759,2995 3010,2836 3028,2823C3055,2803 3061,2792 3058,2768C3055,2740 3017,2715 2498,2389C2178,2189 1931,2040 1917,2040C1905,2040 1889,2045 1882,2052C1873,2061 1870,2235 1870,2771C1870,3417 1871,3480 1887,3495C1896,3504 1913,3510 1924,3508C1936,3505 2181,3356 2470,3176Z"
                  /><path
                    d="M3976,2058C3954,2045 3927,2019 3916,2000C3896,1967 3895,1947 3892,1598L3889,1231L3522,1228C3173,1225 3153,1224 3120,1204C3068,1174 3038,1116 3043,1057C3048,1003 3070,966 3120,932C3153,910 3156,910 3521,910L3890,910L3890,558C3890,350 3894,190 3900,168C3914,119 3976,64 4029,55C4062,50 4080,53 4117,72C4208,117 4204,100 4210,528L4215,905L4590,910C4863,914 4971,918 4987,927C5044,960 5078,1044 5061,1108C5048,1154 4996,1207 4949,1220C4930,1226 4764,1230 4563,1230L4210,1230L4210,1599C4210,1964 4210,1967 4188,2000C4135,2077 4049,2100 3976,2058Z"
                  /></g></svg></span>{{i18n
              "sysaru_app.admin.features.watch_lists.title"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.features.watch_lists.description"
            }}</p>

          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.watch_lists.sync_title"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.watch_lists.sync_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{@controller.watchListSyncEnabled}}
                    {{on "change" @controller.toggleWatchListSync}}
                  />
                  <span class="sa-toggle__track"></span>
                </label>
              </div>
            </div>
          </div>
        </div>
      </div>

      {{! ── Video Thumbnails Card ── }}
      <div class="sa-card sa-card--branding">
        <div class="sa-card__body">
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg
                viewBox="0 -960 960 960"
              ><path
                  d="M160-160q-33 0-56.5-23.5T80-240v-480q0-33 23.5-56.5T160-800h480q33 0 56.5 23.5T720-720v180l160-160v440L720-420v180q0 33-23.5 56.5T640-160H160Zm0-80h480v-480H160v480Zm0 0v-480 480Z"
                /></svg></span>{{i18n
              "sysaru_app.admin.features.video_thumbnails"
            }}</h3>
          <p class="sa-card__description">{{i18n
              "sysaru_app.admin.features.video_thumbnails_description"
            }}</p>

          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.video_thumbnails_row"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.video_thumbnails_row_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{@controller.videoThumbnailsEnabled}}
                    {{on "change" @controller.toggleVideoThumbnails}}
                  />
                  <span class="sa-toggle__track"></span>
                </label>
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.video_min_role"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.video_min_role_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <select
                  class="sa-field__select"
                  {{on "change" @controller.updateVideoMinRole}}
                >
                  {{#each @controller.videoMinRoleOptions as |opt|}}
                    <option
                      value={{opt.value}}
                      selected={{eq @controller.videoMinRole opt.value}}
                    >{{opt.label}}</option>
                  {{/each}}
                </select>
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.video_role_for_posts"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.video_role_for_posts_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{@controller.videoRoleForPosts}}
                    {{on "change" @controller.toggleVideoRoleForPosts}}
                  />
                  <span class="sa-toggle__track"></span>
                </label>
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.video_role_for_messages"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.video_role_for_messages_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{@controller.videoRoleForMessages}}
                    {{on "change" @controller.toggleVideoRoleForMessages}}
                  />
                  <span class="sa-toggle__track"></span>
                </label>
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.video_max_size_mb"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.video_max_size_mb_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <input
                  type="number"
                  min="1"
                  max="4096"
                  value={{@controller.videoMaxSizeMb}}
                  class="sa-field__input"
                  style="max-width: 120px;"
                  {{on "change" @controller.updateVideoMaxSizeMb}}
                />
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">{{i18n
                    "sysaru_app.admin.features.video_allowed_extensions"
                  }}</span>
                <span class="sa-row__desc">{{i18n
                    "sysaru_app.admin.features.video_allowed_extensions_description"
                  }}</span>
              </div>
              <div class="sa-row__control">
                <input
                  type="text"
                  value={{@controller.videoAllowedExtensions}}
                  class="sa-field__input"
                  style="max-width: 200px;"
                  {{on "change" @controller.updateVideoAllowedExtensions}}
                />
              </div>
            </div>
          </div>
        </div>
      </div>

    </:content>
  </SaPageLayout>
</template>

// A flag with no entry above has no translation either: it falls back to its
// own config key, which is what the fallback card is for.
function getFlagLabel(flag) {
  const key = getMeta(flag).labelKey;
  return key ? i18n(key) : flag.config_key;
}

function getFlagDesc(flag) {
  const key = getMeta(flag).descKey;
  return key ? i18n(key) : "";
}

function eq(a, b) {
  return a === b;
}
