# frozen_string_literal: true

module Jobs
  # Re-checks hourly while provisioning is pending. Two PluginStore reads and
  # nothing else when it is not.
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
