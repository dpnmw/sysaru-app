import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaNotificationsRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/notifications/settings.json");
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      controller.resetState();
    }
  }
}
