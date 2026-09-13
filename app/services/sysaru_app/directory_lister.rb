# frozen_string_literal: true

module SysaruApp
  module DirectoryLister
    NAMESPACE      = "sysaru_app"
    LISTED_STORE   = "directory_listed"
    ACTION_STORE   = "directory_last_action"
    VERIFY_PREFIX  = "sysaru_app:dir_verify:"
    VERIFY_TTL_SEC = 600

    # Directory placement vocabularies (lowercase slugs). Keep in sync with
    # settings.yml enum choices and the sysaru-connect Worker's
    # DIRECTORY_CATEGORIES / DIRECTORY_LOCATIONS — the Worker validates and
    # drops anything outside its lists.
    CATEGORIES = %w[
      general creators technology gaming music business education lifestyle
      sports news science health finance travel food arts entertainment
      support
    ].freeze
    LOCATIONS = %w[
      global caribbean south-america central-america mexico united-states
      canada europe united-kingdom africa middle-east russia central-asia
      south-asia india southeast-asia china east-asia korea japan australia
      oceania antarctica
    ].freeze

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
          body: {
            domain: domain,
            action: action,
            token: token,
            # Placement segments ride every opt payload (ignored on remove).
            # Re-listing after changing them is how an already-listed forum
            # updates its directory entry.
            category: SiteSetting.sysaru_app_directory_category,
            location: SiteSetting.sysaru_app_directory_location,
            # Verified = an active push relay licence, not merely installed:
            # the Worker stamps the entry's verified flag from this. The plugin
            # itself is free, so push is the only licence a forum can hold.
            # Re-listing refreshes it, so a lapsed licence loses the badge on
            # the next sync.
            licensed: SysaruApp::PushLicense.activated?,
          }.to_json,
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
