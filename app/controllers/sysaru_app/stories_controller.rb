# frozen_string_literal: true

module SysaruApp
  # GET /sysaru-app/stories
  #
  # Returns the Trending Stories bar payload in a single response. Sources
  # hot topics from Discourse core's `topic_hot_scores` table (the same
  # ranking that powers `/hot.json`), grouped by author. Anonymous users
  # get only public categories' topics; logged-in users get everything
  # Guardian allows.
  #
  # Not gated on any forum feature — Hot is core to Discourse 3.2+, so the
  # endpoint is always available. The drawer entry remains user-toggleable
  # via the sidebar control (storyModeTop10Enabled), so users who don't want
  # the bar can still hide it.
  #
  # Response is cached server-side for 15 minutes — Hot churns on the order
  # of an hour, so the cache stays fresh enough for a discovery surface
  # without each cold device recomputing. The cache key partitions anon
  # vs. logged-in so we don't leak private-category data into the public
  # cache.
  class StoriesController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    CACHE_TTL = 15.minutes
    ALLOWED_WINDOWS = %w[today week].freeze
    DEFAULT_WINDOW = "today"

    def index
      payload = Discourse.cache.fetch(cache_key(window_param), expires_in: CACHE_TTL) do
        SysaruApp::StoriesBuilder.new(guardian: guardian, window: window_param).call
      end

      response.headers["Cache-Control"] = "public, max-age=60"
      render json: payload
    end

    private

    def window_param
      raw = params[:window].to_s
      ALLOWED_WINDOWS.include?(raw) ? raw : DEFAULT_WINDOW
    end

    def cache_key(window)
      # Partition by visibility scope so anonymous responses can't include
      # topics from private categories that a logged-in user could see.
      # `allowed_category_ids` is sorted for cache stability. Bumped to v4
      # so the per-window cache slots don't collide with the v3 single-window
      # payloads.
      scope_token =
        if current_user
          ids = guardian.allowed_category_ids.sort
          "user:#{Digest::MD5.hexdigest(ids.join(','))}"
        else
          "anon"
        end
      "sa:stories:v4:#{window}:#{scope_token}"
    end
  end
end
