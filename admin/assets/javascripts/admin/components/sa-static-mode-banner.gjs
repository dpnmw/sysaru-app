import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { ajax } from "discourse/lib/ajax";

// Renders a warning banner on Branding/Features/Drawer tabs whenever the
// plugin is in static mode — admin edits on those tabs won't reach the
// app until either (a) mode flips back to dynamic, or (b) the app is
// rebuilt with new brand.json defaults.
//
// Lazy-fetches mode once on mount. The /admin/.../mode.json endpoint is
// already cached by browser since the Mode tab loaded it. Falls back to
// rendering nothing on error — banner is informational, not load-bearing.
export default class SaStaticModeBanner extends Component {
  @tracked _mode = null;
  @tracked _checked = false;

  constructor() {
    super(...arguments);
    this._fetchMode();
  }

  async _fetchMode() {
    try {
      const result = await ajax("/admin/plugins/sysaru-app/mode.json");
      this._mode = result.default_mode;
    } catch {
      // Banner stays hidden on error — better than a misleading warning.
    } finally {
      this._checked = true;
    }
  }

  get shouldShow() {
    return this._checked && this._mode === "static";
  }

  <template>
    {{#if this.shouldShow}}
      <div class="sa-static-mode-banner">
        <svg viewBox="0 -960 960 960" width="20" height="20">
          <path d="M40-120l440-760 440 760H40Zm104-60h672L480-760 144-180Zm340-57q12 0 21-9t9-21q0-12-9-21t-21-9q-12 0-21 9t-9 21q0 12 9 21t21 9Zm-30-128h60v-200h-60v200Z"/>
        </svg>
        <span>
          <strong>Static mode is active.</strong>
          Changes you save on this tab will <strong>not</strong> reach the mobile app —
          the app reads from its build-time defaults and ignores plugin updates.
          To make admin edits propagate, switch to Dynamic in the Mode tab.
        </span>
      </div>
    {{/if}}
  </template>
}
