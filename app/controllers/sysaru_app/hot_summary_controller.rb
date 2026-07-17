# frozen_string_literal: true

module SysaruApp
  class HotSummaryController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    LOOKBACK_HOURS = 24 * 7

    UPDATED_AT_CACHE_KEY = "sa:hot_summary:updated_at"
    UPDATED_AT_TTL = 1.hour

    def show
      scope =
        Topic
          .listable_topics
          .visible
          .joins("JOIN topic_hot_scores ON topic_hot_scores.topic_id = topics.id")
          .where.not(user_id: Discourse::SYSTEM_USER_ID)
          .where("topics.bumped_at >= ?", LOOKBACK_HOURS.hours.ago)

      scope = guardian.filter_allowed_categories(scope) if guardian
      count = scope.count

      window_days = SiteSetting.hot_topics_recent_days.to_i

      updated_at =
        if count.positive?
          Discourse.cache.fetch(UPDATED_AT_CACHE_KEY, expires_in: UPDATED_AT_TTL) do
            Time.zone.now.iso8601
          end
        else
          nil
        end

      response.headers["Cache-Control"] = "public, max-age=60"
      render json: {
        count: count,
        window_days: window_days,
        updated_at: updated_at,
      }
    end
  end
end
