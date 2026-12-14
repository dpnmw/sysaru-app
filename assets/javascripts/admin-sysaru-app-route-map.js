export default {
  resource: "admin.adminPlugins.show",

  path: "/plugins",

  map() {
    this.route("sa-overview");
    this.route("sa-analytics");
    this.route("sa-authentication");
    this.route("sa-connect");
    this.route("sa-features");
    this.route("sa-notifications");
    this.route("sa-support");
  },
};
