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
          label: "sysaru_app.admin.analytics.title",
          route: "adminPlugins.show.sa-analytics",
        },
        {
          label: "sysaru_app.admin.authentication.tab",
          route: "adminPlugins.show.sa-authentication",
        },
        {
          label: "sysaru_app.admin.connect.title",
          route: "adminPlugins.show.sa-connect",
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
          label: "sysaru_app.admin.support.title",
          route: "adminPlugins.show.sa-support",
        },
      ]);
    });
  },
};
