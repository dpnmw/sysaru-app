# frozen_string_literal: true

module SysaruApp
  # Backs the Support tab: the install report switch, the installed version
  # and the diagnostic bundle. Update checks are made in the browser.
  class AdminSupportController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def status
      render json: {
               telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled,
               version: installed_version,
             }
    end

    # The whole bundle in one response. Building it touches Redis and the
    # database, so it is a deliberate button press rather than part of #status.
    def diagnostics
      render json: SysaruApp::SupportReport.report
    end

    def update_telemetry
      SiteSetting.sysaru_app_telemetry_enabled =
        ActiveModel::Type::Boolean.new.cast(params[:telemetry_enabled])
      render json: { telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled }
    end

    private

    def installed_version
      plugin = Discourse.plugins.find { |p| p.metadata.name == "sysaru-app" }
      plugin&.metadata&.version || "unknown"
    end
  end
end
