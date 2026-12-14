import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaAnalyticsRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/analytics.json", {
      data: { days: 30 },
    });
  }

  resetController(controller, isExiting) {
    if (isExiting) {
      controller.resetState();
    }
  }
}
