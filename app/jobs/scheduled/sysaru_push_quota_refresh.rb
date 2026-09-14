# frozen_string_literal: true

module Jobs
  # Hourly pull of the daily-allowance snapshot from acmanager, so the Push
  # Service tab can tell an admin how much of today's quota is left BEFORE the
  # relay starts refusing sends. Purely informational: the relay is what
  # enforces the ceiling, and this job never touches entitlement.
  class SysaruPushQuotaRefresh < ::Jobs::Scheduled
    every 1.hour

    def execute(_args)
      return unless SiteSetting.sysaru_app_enabled
      return unless SiteSetting.sysaru_app_push_notifications_enabled
      return unless SysaruApp::PushLicense.activated?
      # A self hosted relay reports nothing to acmanager, so there is no
      # allowance to fetch.
      return if SysaruApp::PushLicense.self_hosted?

      SysaruApp::PushLicense.refresh_quota
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Push quota refresh failed: #{e.message}")
    end
  end
end
