import { withPluginApi } from "discourse/lib/plugin-api";

const PLUGIN_ID = "sysaru-app";

export default {
  name: "sysaru-app-admin-plugin-configuration-nav",

  initialize(container) {
    const currentUser = container.lookup("service:current-user");
    if (!currentUser?.admin) {
      return;
    }

    withPluginApi((api) => {
      api.setAdminPluginIcon(PLUGIN_ID, "mobile-screen");
      api.addAdminPluginConfigurationNav(PLUGIN_ID, [
        {
          label: "sysaru_app.admin.overview.title",
          route: "adminPlugins.show.sa-overview",
        },
        {
          label: "sysaru_app.admin.authentication.title",
          route: "adminPlugins.show.sa-authentication",
        },
        {
          label: "sysaru_app.admin.features.title",
          route: "adminPlugins.show.sa-features",
        },
        {
          label: "sysaru_app.admin.notifications.title",
          route: "adminPlugins.show.sa-notifications",
        },
        {
          label: "sysaru_app.admin.team_access.title",
          route: "adminPlugins.show.sa-team-access",
        },
        {
          label: "sysaru_app.admin.licensed.title",
          route: "adminPlugins.show.sa-licensed",
        },
      ]);
    });
  },
};
