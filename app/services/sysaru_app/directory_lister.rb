# frozen_string_literal: true

module SysaruApp
  # Self-service directory listing. An admin action mints a short-lived token
  # (Redis), POSTs {domain, action, token} to the sysaru-connect Worker, and the
  # Worker calls back verify(token) on THIS forum before writing directory.json.
  # No shared secret: the callback + admin-gating is the auth.
  module DirectoryLister
    NAMESPACE      = "sysaru_app"
    LISTED_STORE   = "directory_listed"
    ACTION_STORE   = "directory_last_action"
    VERIFY_PREFIX  = "sysaru_app:dir_verify:"
    VERIFY_TTL_SEC = 600 # 10 minutes

    module_function

    def store
      PluginStore
    end

    def listed?
      store.get(NAMESPACE, LISTED_STORE) == true
    end

    def last_action
      store.get(NAMESPACE, ACTION_STORE)
    end

    # Perform an opt-in ("add") or opt-out ("remove"). Returns a result hash.
    def request(action)
      action = action.to_s
      return { "error" => "bad_action" } unless %w[add remove].include?(action)

      domain = Discourse.base_url
      host = forum_host
      return { "error" => "local_domain" } if local_domain?(host)

      token = SecureRandom.hex(32)
      Discourse.redis.setex("#{VERIFY_PREFIX}#{token}", VERIFY_TTL_SEC, action)

      result = post_to_worker(domain, action, token)

      Discourse.redis.del("#{VERIFY_PREFIX}#{token}")

      return { "error" => "unreachable" } if result.nil?
      if result["status"] == "listed" || result["status"] == "removed"
        store.set(NAMESPACE, LISTED_STORE, action == "add")
        store.set(NAMESPACE, ACTION_STORE, action)
        return result
      end

      { "error" => (result["error"].presence || "failed") }
    end

    # Called by the public verify endpoint (which the Worker hits).
    def verify(token)
      token = token.to_s
      return nil if token.blank?
      Discourse.redis.get("#{VERIFY_PREFIX}#{token}")
    end

    def worker_url
      SiteSetting.sysaru_app_directory_worker_url.to_s.chomp("/")
    end

    def post_to_worker(domain, action, token)
      response =
        Excon.post(
          "#{worker_url}/opt",
          body: { domain: domain, action: action, token: token }.to_json,
          headers: { "Content-Type" => "application/json" },
          connect_timeout: 5,
          read_timeout: 20,
          write_timeout: 5,
        )
      JSON.parse(response.body)
    rescue Excon::Error, JSON::ParserError, SocketError
      nil
    end

    def forum_host
      URI.parse(Discourse.base_url).host.to_s.downcase
    rescue URI::InvalidURIError
      ""
    end

    def local_domain?(host)
      return true if host.blank?
      return true if %w[localhost 127.0.0.1 ::1].include?(host)
      return true if host.end_with?(".local", ".test", ".localhost")

      false
    end
  end
end
