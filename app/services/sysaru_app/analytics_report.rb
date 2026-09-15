# frozen_string_literal: true

module SysaruApp
  # Everything the Analytics tab shows, for one date range.
  #
  # Two kinds of number live here and the payload says which is which:
  # figures read from what Discourse already stores (app sessions, push
  # devices, posts), and daily counters this plugin records from the day it
  # was installed. A counter has no history before `tracking_since`.
  class AnalyticsReport
    RANGES = [7, 30, 90].freeze

    def initialize(days)
      @days = RANGES.include?(days.to_i) ? days.to_i : 30
      @today = Date.current
      @dates = ((@today - (@days - 1))..@today).to_a
      @since = @dates.first
    end

    def call
      {
        days: @days,
        dates: @dates.map(&:iso8601),
        tracking_since: DailyStat.minimum(:date)&.iso8601,
        glance: glance,
        growth: growth,
        push: push,
        engagement: engagement,
        landing: landing,
      }
    end

    private

    def now
      @now ||= Time.zone.now
    end

    def glance
      active_today = AppSessions.active_user_count(now.beginning_of_day)
      active_7d = AppSessions.active_user_count(7.days.ago)
      active_30d = AppSessions.active_user_count(30.days.ago)
      members_30d = User.real.where("last_seen_at >= ?", 30.days.ago).count

      {
        active_today: active_today,
        # Same day last week, when the snapshot job had already run then.
        active_today_last_week: DailyStat.find_by(metric: "active_users", date: @today - 7)&.value,
        active_7d: active_7d,
        active_30d: active_30d,
        members_active_30d: members_30d,
        share_percent: members_30d > 0 ? ((active_30d * 100.0) / members_30d).round : nil,
      }
    end

    def growth
      sign_ins =
        AppSessions
          .keys
          .where("user_api_keys.created_at >= ?", @since.beginning_of_day)
          .group("DATE(user_api_keys.created_at)")
          .count
          .transform_keys { |k| k.to_date }

      {
        active_series: DailyStat.series("active_users", @dates),
        sign_in_series: @dates.map { |d| sign_ins[d] || 0 },
        sign_ins_total: sign_ins.values.sum,
        sign_outs: AppSessions.keys.where("user_api_keys.revoked_at >= ?", @since.beginning_of_day).count,
        retention: retention,
      }
    end

    # Of the members whose first app sign-in was 30 to 60 days ago, the share
    # who used the app in the last 7 days.
    def retention
      first_sign_in =
        AppSessions.keys.group("user_api_keys.user_id").minimum("user_api_keys.created_at")
      cohort =
        first_sign_in.select { |_id, at| at >= 60.days.ago && at < 30.days.ago }.keys
      return { cohort: 0, retained: 0, percent: nil } if cohort.empty?

      retained =
        AppSessions
          .keys
          .where(user_api_keys: { user_id: cohort })
          .where("user_api_keys.last_used_at >= ?", 7.days.ago)
          .distinct
          .count(:user_id)

      { cohort: cohort.size, retained: retained, percent: ((retained * 100.0) / cohort.size).round }
    end

    def push
      platforms = FcmSubscription.group(:platform).count
      active_ids = AppSessions.active_user_ids(30.days.ago)
      with_push =
        active_ids.empty? ? 0 : FcmSubscription.where(user_id: active_ids).distinct.count(:user_id)

      by_type =
        DailyStat::PUSH_CATEGORIES.index_with { |c| DailyStat.sum_since("push_sent.#{c}", @since) }
      sent = by_type.values.sum
      failed = DailyStat.sum_since("push_failed", @since)

      {
        enabled: SiteSetting.sysaru_app_push_notifications_enabled,
        devices: {
          ios: platforms["ios"].to_i,
          android: platforms["android"].to_i,
          macos: platforms["macos"].to_i,
        },
        reach: {
          with_push: with_push,
          active: active_ids.size,
          percent: active_ids.empty? ? nil : ((with_push * 100.0) / active_ids.size).round,
        },
        sent: sent,
        failed: failed,
        failed_percent: (sent + failed) > 0 ? ((failed * 1000.0) / (sent + failed)).round / 10.0 : nil,
        by_type: by_type,
        tokens_removed: DailyStat.sum_since("push_tokens_removed", @since),
      }
    end

    def engagement
      from_app = DailyStat.sum_since("posts_from_app", @since)
      total =
        Post
          .where("posts.created_at >= ?", @since.beginning_of_day)
          .where("posts.user_id > 0")
          .where(post_type: Post.types[:regular], deleted_at: nil)
          .count

      {
        posts_from_app: from_app,
        posts_total: total,
        posts_percent: total > 0 ? [((from_app * 100.0) / total).round, 100].min : nil,
        features: {
          hot_topics: DailyStat.sum_since("feature.hot_topics", @since),
          watch_mode_sync: DailyStat.sum_since("feature.watch_mode_sync", @since),
        },
      }
    end

    # Sysaru Web records its own views and store badge clicks. Shown only when
    # that plugin is installed and has its table.
    def landing
      installed =
        defined?(::SysaruWeb) && ActiveRecord::Base.connection.data_source_exists?("sysaru_web_daily_stats")
      return { installed: false } unless installed

      rows =
        DB.query(<<~SQL, since: @since)
          SELECT metric, SUM(value) AS total
          FROM sysaru_web_daily_stats
          WHERE date >= :since
          GROUP BY metric
        SQL
      totals = rows.to_h { |r| [r.metric, r.total.to_i] }
      views = totals["landing_views"].to_i
      clicks = totals["app_badge_clicks"].to_i

      {
        installed: true,
        enabled: SiteSetting.respond_to?(:sysaru_web_enabled) && SiteSetting.sysaru_web_enabled,
        views: views,
        clicks: clicks,
        click_percent: views > 0 ? ((clicks * 1000.0) / views).round / 10.0 : nil,
      }
    rescue StandardError
      { installed: false }
    end
  end
end
