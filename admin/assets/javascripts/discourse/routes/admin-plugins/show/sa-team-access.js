import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaTeamAccessRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/team/status.json");
  }
}
