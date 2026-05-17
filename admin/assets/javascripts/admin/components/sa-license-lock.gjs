import Component from "@glimmer/component";

export default class SaLicenseLock extends Component {
  <template>
    <div class="sa-license-lock">
      <div class="sa-license-lock__content">
        <span class="sa-license-lock__icon">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0110 0v4"/></svg>
        </span>
        <span class="sa-license-lock__text">Requires licence to unlock</span>
        <a href="/admin/plugins/sysaru-app/sa-premium" class="sa-license-lock__btn">Get a Licence</a>
      </div>
    </div>
  </template>
}
