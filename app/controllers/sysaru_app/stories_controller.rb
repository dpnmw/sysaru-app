# frozen_string_literal: true

module SysaruApp
  class StoriesController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    CACHE_TTL = 15.minutes
    UNSETTLED_TTL = 1.minute
    ALLOWED_WINDOWS = %w[today week].freeze
    DEFAULT_WINDOW = "today"

    def index
      SysaruApp::AppSessions.count_request(request, "feature.hot_topics")
      state = SysaruApp::MembershipLocks.state
      payload = saved_payload(state)

      response.headers["Cache-Control"] = (
        if state.shareable?
          "public, max-age=60"
        else
          "private, max-age=0, must-revalidate"
        end
      )
      render json: payload
    end

    private

    def saved_payload(state)
      key = cache_key(window_param, state)
      saved = Discourse.cache.read(key) if state.known
      return saved if saved

      builder = SysaruApp::StoriesBuilder.new(guardian: guardian, window: window_param)
      payload = builder.call
      if state.known && SysaruApp::MembershipLocks.state == state
        Discourse.cache.write(
          key,
          payload,
          expires_in: builder.settled? ? CACHE_TTL : UNSETTLED_TTL,
        )
      end
      payload
    end

    def window_param
      raw = params[:window].to_s
      ALLOWED_WINDOWS.include?(raw) ? raw : DEFAULT_WINDOW
    end

    def cache_key(window, state)
      scope_token =
        if current_user
          ids = guardian.allowed_category_ids.sort
          "user:#{Digest::MD5.hexdigest(ids.join(','))}"
        else
          "anon"
        end
      ["sa:stories:v4:#{window}:#{scope_token}", state.stamp].compact.join(":")
    end
  end
end
