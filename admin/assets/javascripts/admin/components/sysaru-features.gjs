import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import SaPageLayout from "./sa-page-layout";

const FLAG_META = {
  showPostParticipants: {
    label: "Show Post Participants",
    desc: "Display participant avatars at the bottom of posts on the home feed",
    type: "boolean",
  },
  storyCount: {
    label: "Stories to Show",
    desc: "How many contributor stories the app displays in the story bar.",
    type: "select",
    options: ["15", "30"],
  },
};

function getMeta(flag) {
  return FLAG_META[flag.config_key] || { label: flag.config_key, desc: "", type: "text" };
}

function isBooleanFlag(flag) {
  return getMeta(flag).type === "boolean";
}

function isSelectFlag(flag) {
  return getMeta(flag).type === "select";
}

function isTextFlag(flag) {
  const meta = getMeta(flag);
  return meta.type !== "boolean" && meta.type !== "select";
}

function getOptions(flag) {
  return getMeta(flag).options || [];
}

function isBoolTrue(flag) {
  return flag.config_value === "true";
}

export default class SysaruFeatures extends Component {
  <template>
    <SaPageLayout @titleLabel="sysaru_app.admin.features.title" @descriptionLabel="sysaru_app.admin.features.description">
      <:icon>
        <svg viewBox="0 -960 960 960" width="24" height="24" fill="white">
          <path d="M446.67-120v-280L249.33-202.33l-47-47L400-446.67H120v-66.66h280.67l-198.34-198 47-47 197.34 197.66V-840h66.66v280l198-198.33 47 47-198.33 198h280v66.66H560.67l197.66 197.34-47 47-198-198.34V-120h-66.66Z" />
        </svg>
      </:icon>
      <:content>

      {{! ── Feature Flags Card ── }}
      <div class="sa-card sa-card--features">
        <div class="sa-card__body">
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg viewBox="0 -960 960 960"><path d="M446.67-120v-280L249.33-202.33l-47-47L400-446.67H120v-66.66h280.67l-198.34-198 47-47 197.34 197.66V-840h66.66v280l198-198.33 47 47-198.33 198h280v66.66H560.67l197.66 197.34-47 47-198-198.34V-120h-66.66Z"/></svg></span>Feature Flags</h3>
          <p class="sa-card__description">Control app behavior and UI layout options. Changes take effect on the next app launch.</p>

          {{#each @controller.computedFlags as |flag|}}
            <div class="sa-flag-row">
              <div class="sa-flag-row__info">
                <span class="sa-flag-row__key">{{getFlagLabel flag}}</span>
                <span class="sa-flag-row__desc">{{getFlagDesc flag}}</span>
              </div>

              <div class="sa-flag-row__control">
                {{#if (isBooleanFlag flag)}}
                  <label class="sa-toggle">
                    <input
                      type="checkbox"
                      checked={{isBoolTrue flag}}
                      {{on "change" (fn @controller.toggleFlag flag)}}
                    />
                    <span class="sa-toggle__track"></span>
                  </label>
                {{else if (isSelectFlag flag)}}
                  <select
                    class="sa-field__select"
                    {{on "change" (fn @controller.updateFlagValue flag)}}
                  >
                    {{#each (getOptions flag) as |opt|}}
                      <option value={{opt}} selected={{eq flag.config_value opt}}>{{opt}}</option>
                    {{/each}}
                  </select>
                {{else}}
                  <input
                    type="text"
                    value={{flag.config_value}}
                    class="sa-field__input"
                    style="max-width: 200px;"
                    {{on "input" (fn @controller.updateFlagValue flag)}}
                  />
                {{/if}}
              </div>
            </div>
          {{/each}}
        </div>
      </div>

      {{! ── Watch Lists Card ── }}
      <div class="sa-card sa-card--branding">
        <div class="sa-card__body">
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg viewBox="0 -960 960 960"><path d="M627-210q17-33 26-69.5t9-75.5q0-80-35-146.5T532-612l-92 92v-320h320l-92 92q52 47 83 112t31 141q0 91-42.5 165T627-210Zm-427 90 92-92q-53-47-83.5-112T178-465q0-91 42.5-165T334-750q-17 33-26.5 69.5T298-605q0 80 35.5 146.5T428-348l92-92v320H200Z"/></svg></span>Watch Lists</h3>
          <p class="sa-card__description">Custom playlists in the mobile and desktop app. With sync on, each member's playlists are stored on this forum, so a new device restores them instead of starting empty.</p>

          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">Playlist Sync</span>
                <span class="sa-row__desc">Stores one playlist document per member on this forum. Off by default. With it off, the app keeps playlists on the device only, and nothing is stored here.</span>
              </div>
              <div class="sa-row__control">
                <label class="sa-toggle">
                  <input
                    type="checkbox"
                    checked={{@controller.cinemaSyncEnabled}}
                    {{on "change" @controller.toggleCinemaSync}}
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
          <h3 class="sa-card__heading"><span class="sa-card__heading-icon"><svg viewBox="0 -960 960 960"><path d="M160-160q-33 0-56.5-23.5T80-240v-480q0-33 23.5-56.5T160-800h480q33 0 56.5 23.5T720-720v180l160-160v440L720-420v180q0 33-23.5 56.5T640-160H160Z"/></svg></span>Video Thumbnails</h3>
          <p class="sa-card__description">Automatically set video poster thumbnails as topic images for mobile app video uploads.</p>

          <div class="sa-fields">
            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">Video Thumbnails Enabled</span>
                <span class="sa-row__desc">When enabled, video poster frames are extracted and set as topic thumbnail images. Also shows the video upload button in the mobile app.</span>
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
                <span class="sa-row__title">Minimum Role</span>
                <span class="sa-row__desc">Lowest forum role allowed to upload videos in the mobile app. Staff = admins + moderators.</span>
              </div>
              <div class="sa-row__control">
                <select
                  class="sa-field__select"
                  {{on "change" @controller.updateVideoMinRole}}
                >
                  {{#each @controller.videoMinRoleOptions as |opt|}}
                    <option value={{opt.value}} selected={{eq @controller.videoMinRole opt.value}}>{{opt.label}}</option>
                  {{/each}}
                </select>
              </div>
            </div>

            <div class="sa-row">
              <div class="sa-row__label">
                <span class="sa-row__title">Max File Size (MB)</span>
                <span class="sa-row__desc">Largest video file the app will allow uploading. Default 64.</span>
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
                <span class="sa-row__title">Allowed Extensions</span>
                <span class="sa-row__desc">Comma-separated list of file extensions the app will accept. Supported: mp4, mov, m4v, webm, mkv, avi, 3gp. Default mp4.</span>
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
}

function getFlagLabel(flag) {
  return getMeta(flag).label;
}

function getFlagDesc(flag) {
  return getMeta(flag).desc;
}

function eq(a, b) {
  return a === b;
}
