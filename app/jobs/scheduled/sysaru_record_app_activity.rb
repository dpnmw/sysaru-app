# frozen_string_literal: true

module Jobs
  # Snapshots today's active app users every 10 minutes.
  #
  # Discourse keeps only each session's LAST use, so yesterday's count can no
  # longer be read once members open the app again today. The last snapshot of
  # the day stands as that day's figure, so a member who first opened the app in
  # the final minutes of a day may be missed by it.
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
