import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaDrawerRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/drawer/items.json");
  }
}
