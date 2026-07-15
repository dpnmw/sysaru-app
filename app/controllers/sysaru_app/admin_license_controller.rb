# frozen_string_literal: true

module SysaruApp
  # Admin tab backend for the per-forum license (Channel A). Validates against
  # acmanager via LicenseChecker and drives the app's opaque SysaruAppEngine flag.
  # Server-side only — never reached by the mobile app.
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

    private

    def present(s)
      {
        active: s["active"],
        status: s["status"],
        tier: s["tier"],
        expires_at: s["expires_at"],
        error: s["error"],
        license_key_masked: s["license_key_masked"],
      }
    end
  end
end
