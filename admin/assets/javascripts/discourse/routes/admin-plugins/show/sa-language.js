import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";

export default class SaLanguageRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/plugins/sysaru-app/language/locales.json");
  }
}
