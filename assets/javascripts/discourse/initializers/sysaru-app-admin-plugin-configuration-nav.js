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
          label: "sysaru_app.admin.mode.title",
          route: "adminPlugins.show.sa-mode",
        },
        {
          label: "sysaru_app.admin.authentication.title",
          route: "adminPlugins.show.sa-authentication",
        },
        {
          label: "sysaru_app.admin.branding.title",
          route: "adminPlugins.show.sa-branding",
        },
        {
          label: "sysaru_app.admin.drawer.title",
          route: "adminPlugins.show.sa-drawer",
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
          label: "sysaru_app.admin.language.title",
          route: "adminPlugins.show.sa-language",
        },
        {
          label: "sysaru_app.admin.licensing.title",
          route: "adminPlugins.show.sa-premium",
        },
      ]);
    });
  },
};
