import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { i18n } from "discourse-i18n";

export default class SaTeamAccessController extends Controller {
  @service toasts;

  @tracked state = null; // overrides model after any mutation
  @tracked licenseKeyInput = "";
  @tracked newMemberEmail = "";
  @tracked busy = false;

  get data() {
    return this.state ?? this.model ?? {};
  }

  get activated() {
    return this.data.activated === true;
  }

  get members() {
    return this.data.members ?? [];
  }

  get activeMembers() {
    return this.members.filter((m) => m.status === "active");
  }

  get seatsUsed() {
    return this.data.seats_used ?? this.activeMembers.length;
  }

  get seatLimit() {
    return this.data.seat_limit ?? 0;
  }

  get seatsFull() {
    return this.seatLimit > 0 && this.seatsUsed >= this.seatLimit;
  }

  async refresh() {
    this.state = await ajax("/admin/plugins/sysaru-app/team/status.json");
  }

  @action
  updateLicenseKey(event) {
    this.licenseKeyInput = event.target.value;
  }

  @action
  updateNewMemberEmail(event) {
    this.newMemberEmail = event.target.value;
  }

  @action
  async activate() {
    const key = this.licenseKeyInput.trim();
    if (!key) {
      return;
    }
    this.busy = true;
    try {
      await ajax("/admin/plugins/sysaru-app/team/activate.json", {
        type: "POST",
        data: { license_key: key },
      });
      this.licenseKeyInput = "";
      await this.refresh();
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.team_access.activated_toast") },
        duration: 3000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.busy = false;
    }
  }

  @action
  async addMember() {
    const email = this.newMemberEmail.trim();
    if (!email) {
      return;
    }
    this.busy = true;
    try {
      await ajax("/admin/plugins/sysaru-app/team/members.json", {
        type: "POST",
        data: { email },
      });
      this.newMemberEmail = "";
      await this.refresh();
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.team_access.member_added") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.busy = false;
    }
  }

  @action
  async removeMember(member) {
    this.busy = true;
    try {
      await ajax(
        `/admin/plugins/sysaru-app/team/members/${encodeURIComponent(member.email)}.json`,
        { type: "DELETE" }
      );
      await this.refresh();
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.team_access.member_removed") },
        duration: 2000,
      });
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.busy = false;
    }
  }

  @action
  async copyTeamId() {
    try {
      await navigator.clipboard.writeText(this.data.team_id ?? "");
      this.toasts.success({
        data: { message: i18n("sysaru_app.admin.team_access.copied") },
        duration: 1500,
      });
    } catch {
      // Clipboard unavailable (http/permissions) — the id is visible to select.
    }
  }
}
