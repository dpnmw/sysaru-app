# frozen_string_literal: true

module SysaruApp
  # A daily count behind the Analytics tab.
  #
  # Writes are single upserts so concurrent jobs and requests never lose an
  # increment, and every writer swallows its own errors: a counter must never
  # break a push, a post or a page.
  class DailyStat < ActiveRecord::Base
    self.table_name = "sysaru_app_daily_stats"

    PUSH_CATEGORIES = %w[replies mentions messages likes chat rooms other].freeze

    def self.increment!(metric, by = 1, date: Date.current)
      return if by.to_i <= 0

      DB.exec(<<~SQL, date: date, metric: metric.to_s, by: by.to_i)
        INSERT INTO sysaru_app_daily_stats (date, metric, value)
        VALUES (:date, :metric, :by)
        ON CONFLICT (date, metric)
        DO UPDATE SET value = sysaru_app_daily_stats.value + EXCLUDED.value
      SQL
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Analytics counter #{metric} failed: #{e.message}")
    end

    # For a snapshot that only grows through the day, such as active users.
    def self.record_max!(metric, value, date: Date.current)
      DB.exec(<<~SQL, date: date, metric: metric.to_s, value: value.to_i)
        INSERT INTO sysaru_app_daily_stats (date, metric, value)
        VALUES (:date, :metric, :value)
        ON CONFLICT (date, metric)
        DO UPDATE SET value = GREATEST(sysaru_app_daily_stats.value, EXCLUDED.value)
      SQL
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] Analytics snapshot #{metric} failed: #{e.message}")
    end

    def self.sum_since(metric, since_date)
      where(metric: metric.to_s).where("date >= ?", since_date).sum(:value).to_i
    end

    def self.series(metric, dates)
      rows = where(metric: metric.to_s, date: dates.first..dates.last).pluck(:date, :value).to_h
      dates.map { |d| rows[d] }
    end

    # Push alert category for a Discourse notification type, as sent in the
    # push payload (an integer, stringified).
    def self.push_category(notification_type)
      types = Notification.types
      case notification_type.to_s.to_i
      when types[:replied], types[:quoted], types[:posted], types[:watching_first_post]
        "replies"
      when types[:mentioned], types[:group_mentioned]
        "mentions"
      when types[:private_message]
        "messages"
      when types[:liked], types[:liked_consolidated]
        "likes"
      when types[:chat_mention], types[:chat_message]
        "chat"
      else
        "other"
      end
    end
  end
end
