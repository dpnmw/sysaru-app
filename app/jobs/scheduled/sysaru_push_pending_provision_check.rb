# frozen_string_literal: true

module Jobs
  # While a license is active but its relay is still being provisioned in
  # acmanager, re-check hourly so push lights up within the hour of
  # provisioning instead of waiting for the daily refresh. No-ops (cheaply,
  # two PluginStore reads) whenever nothing is pending.
  class SysaruPushPendingProvisionCheck < ::Jobs::Scheduled
    every 1.hour

    def execute(_args)
      return unless SiteSetting.sysaru_app_enabled
      return unless SysaruApp::PushLicense.pending_provisioning?

      SysaruApp::PushLicense.refresh
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Pending provision check failed: #{e.message}")
    end
  end
end
