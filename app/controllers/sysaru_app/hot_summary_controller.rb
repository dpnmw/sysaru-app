# frozen_string_literal: true

module SysaruApp
  # GET /sysaru-app/hot/summary
  #
  # Lightweight summary for the Sysaru app's "Hot" filter header card.
  # Counts the trending topics the user is about to scroll — the same set
  # that powers the Trending Stories bar — by joining `topic_hot_scores`
  # against visible, listable topics with recent activity. This matches
  # Stories' source rather than `TopicHotScore.hottest_topic_ids` (the
  # capped top-10% cache), which is often empty on quiet forums even when
  # there's plenty of trending material to surface.
  #
  # `window_days` mirrors `SiteSetting.hot_topics_recent_days` so the
  # client can render "Trending in the last N days" without a second
  # round-trip. `updated_at` reflects when we last observed any rows;
  # the underlying `topic_hot_scores` table is refreshed every 10 minutes
  # by `Jobs::UpdateTopicHotScores`.
  class HotSummaryController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    # Match StoriesBuilder's lookback so the count agrees with what Stories
    # surfaces. A week of activity is a reasonable "trending" horizon and
    # stays consistent with how users intuit "hot right now".
    LOOKBACK_HOURS = 24 * 7

    # In-memory shim cache for `updated_at`. The underlying hot scores live
    # in `topic_hot_scores`; we just remember when we last observed a
    # non-empty result so the client can show "Updated X minutes ago".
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
