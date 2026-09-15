# frozen_string_literal: true

module Jobs
  # Hourly refresh of the stored allowance snapshot shown on the admin tab.
  # Informational only: this job changes nothing about delivery.
  class SysaruPushQuotaRefresh < ::Jobs::Scheduled
    every 1.hour

    def execute(_args)
      return unless SiteSetting.sysaru_app_enabled
      return unless SiteSetting.sysaru_app_push_notifications_enabled
      return unless SysaruApp::PushLicense.activated?
      # Self hosted delivery has no snapshot to fetch.
      return if SysaruApp::PushLicense.self_hosted?

      SysaruApp::PushLicense.refresh_quota
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Push quota refresh failed: #{e.message}")
    end
  end
end
