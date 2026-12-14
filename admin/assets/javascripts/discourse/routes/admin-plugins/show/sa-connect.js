import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaConnectRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/directory/status.json");
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      controller.resetState();
    }
  }
}
