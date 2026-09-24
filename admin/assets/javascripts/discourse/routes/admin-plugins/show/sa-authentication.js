import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaAuthenticationRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/auth/status.json");
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      controller.resetState();
    }
  }
}
