# frozen_string_literal: true

module Jobs
  # Snapshots today's active sessions every 10 minutes.
  #
  # Discourse keeps only each user API key's LAST use, so a day's count cannot
  # be read back once the same keys are used again the next day. The last
  # snapshot of the day stands as that day's figure.
  class SysaruRecordAppActivity < ::Jobs::Scheduled
    every 10.minutes

    def execute(_args)
      return unless SiteSetting.sysaru_app_enabled

      count = SysaruApp::AppSessions.active_user_count(Time.zone.now.beginning_of_day)
      SysaruApp::DailyStat.record_max!("active_users", count)
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Recording app activity failed: #{e.message}")
    end
  end
end
