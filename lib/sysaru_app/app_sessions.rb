# frozen_string_literal: true

module SysaruApp
  # Which user API keys belong to the app.
  #
  # Native sign-in (password and email code) always uses the plugin's own
  # client id. Browser sign-in uses a random client id per device, named after
  # the app's slug, so those are matched on the application name instead. A
  # Branded App adds its own slug to sysaru_app_analytics_app_names.
  module AppSessions
    module_function

    def app_names
      SiteSetting.sysaru_app_analytics_app_names.to_s.split("|").map { |n| n.strip.downcase }.reject(&:blank?)
    end

    def keys
      names = app_names
      scope = UserApiKey.joins(:client)
      if names.any?
        scope.where(
          "user_api_key_clients.client_id = :cid OR lower(user_api_key_clients.application_name) IN (:names)",
          cid: SysaruApp::NativeAuthController::CLIENT_ID,
          names: names,
        )
      else
        scope.where(user_api_key_clients: { client_id: SysaruApp::NativeAuthController::CLIENT_ID })
      end
    end

    def active_user_count(since)
      keys.where("user_api_keys.last_used_at >= ?", since).distinct.count(:user_id)
    end

    def active_user_ids(since)
      keys.where("user_api_keys.last_used_at >= ?", since).distinct.pluck(:user_id)
    end

    # True when this request was made with one of the app's user API keys.
    # Memoised on the request env so a controller can ask more than once.
    def from_app?(request)
      env = request.env
      return env["sysaru_app.from_app"] if env.key?("sysaru_app.from_app")

      raw = env[Auth::DefaultCurrentUserProvider::USER_API_KEY]
      env["sysaru_app.from_app"] =
        if raw.blank?
          false
        else
          keys.where(user_api_keys: { key_hash: ApiKey.hash_key(raw) }).exists?
        end
    rescue StandardError
      false
    end

    def count_request(request, metric)
      SysaruApp::DailyStat.increment!(metric) if from_app?(request)
    rescue StandardError
      nil
    end
  end
end
