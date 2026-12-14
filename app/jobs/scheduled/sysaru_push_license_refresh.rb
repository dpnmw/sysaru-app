# frozen_string_literal: true

module Jobs
  class SysaruPushLicenseRefresh < ::Jobs::Scheduled
    every 1.day

    def execute(args)
      return unless SiteSetting.sysaru_app_enabled

      SysaruApp::PushLicense.refresh
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Push license refresh failed: #{e.message}")
    end
  end
end
