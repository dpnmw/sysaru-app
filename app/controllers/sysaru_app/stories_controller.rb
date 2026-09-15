# frozen_string_literal: true

module SysaruApp
  class StoriesController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    CACHE_TTL = 15.minutes
    ALLOWED_WINDOWS = %w[today week].freeze
    DEFAULT_WINDOW = "today"

    def index
      SysaruApp::AppSessions.count_request(request, "feature.hot_topics")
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
