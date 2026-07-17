# frozen_string_literal: true

module Jobs
  # Daily push-license ping home. Re-validates the stored push key against
  # acmanager, which (1) keeps active/expiry state fresh without the admin
  # visiting the page, and (2) lets acmanager observe this server's current
  # egress IP so a server move surfaces as IP drift instead of silently
  # dropped pushes. The relay independently re-checks acmanager on the same
  # daily cadence, so one day is the system's propagation window end-to-end.
  #
  # No-op unless a push license was ever activated; transient network failures
  # never overwrite a working cached status (see PushLicense.refresh).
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
