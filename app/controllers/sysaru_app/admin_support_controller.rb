# frozen_string_literal: true

module SysaruApp
  # Backs the Support tab. The plugin is free, so there is no licence here:
  # only the telemetry switch and the installed version. Update checks come
  # from Docker Manager in the browser, the same source as the Update page.
  # The push relay licence lives in AdminNotificationsController.
  class AdminSupportController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def status
      render json: {
               telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled,
               version: installed_version,
             }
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
