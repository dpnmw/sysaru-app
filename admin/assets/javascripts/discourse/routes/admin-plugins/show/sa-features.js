import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaFeaturesRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/features/flags.json");
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      controller.resetState();
    }
  }
}
