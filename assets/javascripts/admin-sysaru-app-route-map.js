export default {
  resource: "admin.adminPlugins.show",

  path: "/plugins",

  map() {
    this.route("sa-overview");
    this.route("sa-mode");
    this.route("sa-authentication");
    this.route("sa-branding");
    this.route("sa-drawer");
    this.route("sa-features");
    this.route("sa-notifications");
    this.route("sa-language");
    this.route("sa-premium");
  },
};
