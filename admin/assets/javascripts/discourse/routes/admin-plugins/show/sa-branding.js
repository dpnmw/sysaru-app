import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaBrandingRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/configs.json");
  }
}
