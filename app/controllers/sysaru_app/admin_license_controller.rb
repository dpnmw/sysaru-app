# frozen_string_literal: true

module SysaruApp
  class AdminLicenseController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def status
      render json: present(SysaruApp::LicenseChecker.status)
    end

    def check
      render json: present(SysaruApp::LicenseChecker.status(force: true))
    end

    def activate
      key = params[:license_key].to_s.strip
      return render json: { error: "License key required" }, status: 422 if key.blank?

      render json: present(SysaruApp::LicenseChecker.activate(key))
    end

    def reset
      render json: present(SysaruApp::LicenseChecker.reset)
    end

    def update_telemetry
      SiteSetting.sysaru_app_telemetry_enabled =
        ActiveModel::Type::Boolean.new.cast(params[:telemetry_enabled])
      render json: { telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled }
    end

    private

    def present(s)
      {
        active: s["active"],
        status: s["status"],
        tier: s["tier"],
        expires_at: s["expires_at"],
        error: s["error"],
        license_key_masked: s["license_key_masked"],
        telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled,
      }
    end
  end
end
