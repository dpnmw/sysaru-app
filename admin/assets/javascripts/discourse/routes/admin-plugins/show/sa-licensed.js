import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaLicensedRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/license/status.json");
  }
}
