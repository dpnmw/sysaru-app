# frozen_string_literal: true

module SysaruApp
  # Push add-on activation against acmanager's /api/push/activate.
  #
  # Push is its own paid entitlement (a per-forum hosted relay), separate from
  # the plugin's general license. Activating it does two things at once:
  #   1. the forum SERVER contacts acmanager, so acmanager captures + TOFU-locks
  #      this forum's egress IP (the relay later enforces against it), and
  #   2. acmanager returns the dedicated relay URL + bearer pass, which we store
  #      into the Sysaru Relay settings (auto-populate).
  #
  # Until activated, the relay settings stay blank and the admin UI shows the
  # section locked. Fail-closed: any uncertainty resolves to "not activated".
  module PushLicense
    NAMESPACE    = "sysaru_app"
    KEY_STORE    = "push_license_key"
    STATUS_STORE = "push_status"

    module_function

    def store
      PluginStore
    end

    def activated?
      st = store.get(NAMESPACE, STATUS_STORE)
      st.is_a?(Hash) && st["active"] == true
    end

    # Cached status hash for the admin UI (never re-hits acmanager on read).
    def status
      st = store.get(NAMESPACE, STATUS_STORE)
      st.is_a?(Hash) ? st : { "active" => false }
    end

    # Activate (or re-validate) the push add-on. Returns a status hash. On
    # success, auto-populates the Sysaru Relay URL + token settings.
    def activate(license_key)
      key = license_key.to_s.strip
      return failure("no_key") if key.blank?

      domain = forum_domain
      return failure("local_domain") if local_domain?(domain)

      result = remote_activate(key, domain)
      return failure("unreachable") if result.nil?
      return persist(failure(result["error"])) if result["error"]

      # Success — auto-populate the PROVISIONED relay slots (hidden from the
      # admin). The custom URL/token the admin may have set is left untouched, so
      # switching the relay mode flips between the two without losing either.
      SiteSetting.sysaru_app_push_relay_provisioned_url = result["relay_url"].to_s.strip
      if result["relay_pass"].present?
        SiteSetting.sysaru_app_push_relay_provisioned_token = result["relay_pass"].to_s.strip
      end
      store.set(NAMESPACE, KEY_STORE, key)

      persist({
        "active"             => result["active"] == true,
        "relay_url"          => result["relay_url"],
        "expires_at"         => result["expires_at"],
        "ip_mismatch"        => result["ip_mismatch"] == true,
        "license_key_masked" => mask(key),
        "checked_at"         => Time.now.utc.iso8601,
      })
    end

    # Daily re-validation with the stored key (scheduled job). Keeps expiry and
    # active state fresh and lets acmanager observe this server's current
    # egress IP (drift detection after a server move — the lock itself is
    # TOFU'd server-side and never changed by a ping). Safe on flaky networks:
    # activate() only persists definitive answers, so an unreachable acmanager
    # leaves the cached status untouched instead of locking a working setup.
    def refresh
      key = store.get(NAMESPACE, KEY_STORE).to_s.strip
      activate(key) if key.present?
    end

    # Clear the add-on locally: drops the stored status + the relay settings. Does
    # NOT revoke the license at acmanager (that's a billing/ACP concern).
    def deactivate
      store.remove(NAMESPACE, STATUS_STORE)
      store.remove(NAMESPACE, KEY_STORE)
      # Drop the provisioned relay and fall back to provisioned mode. The admin's
      # own custom URL/token are left intact (re-activating restores their setup).
      SiteSetting.sysaru_app_push_relay_provisioned_url = ""
      SiteSetting.sysaru_app_push_relay_provisioned_token = ""
      SiteSetting.sysaru_app_push_relay_mode = "provisioned"
      # Re-lock cleanly: with no relay behind it, push must be off.
      SiteSetting.sysaru_app_push_notifications_enabled = false
      { "active" => false }
    end

    def activate_url
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      "#{base}/api/push/activate"
    end

    def remote_activate(key, domain)
      response =
        Excon.post(
          activate_url,
          body: { license_key: key, domain: domain }.to_json,
          headers: { "Content-Type" => "application/json" },
          connect_timeout: 5,
          read_timeout: 5,
          write_timeout: 5,
        )
      data = JSON.parse(response.body) rescue {}

      if response.status == 200
        {
          "relay_url"   => data["relay_url"],
          "relay_pass"  => data["relay_pass"],
          "expires_at"  => data["expires_at"],
          "active"      => data["active"] == true,
          "ip_mismatch" => data["ip_mismatch"] == true,
        }
      else
        # acmanager uses uniform failures: invalid_license / not_provisioned / …
        { "error" => (data["error"].presence || "invalid_license") }
      end
    rescue Excon::Error, JSON::ParserError, SocketError
      nil
    end

    def forum_domain
      URI.parse(Discourse.base_url).host.to_s.downcase
    rescue URI::InvalidURIError
      ""
    end

    def local_domain?(domain)
      return true if domain.blank?
      return true if %w[localhost 127.0.0.1 ::1].include?(domain)
      return true if domain.end_with?(".local", ".test", ".localhost")

      false
    end

    def mask(key)
      return nil if key.blank?

      key.length > 8 ? "#{key[0, 4]}…#{key[-4, 4]}" : key
    end

    def failure(reason)
      {
        "active"             => false,
        "error"              => reason,
        "license_key_masked" => mask(store.get(NAMESPACE, KEY_STORE)),
        "checked_at"         => Time.now.utc.iso8601,
      }
    end

    def persist(status_hash)
      store.set(NAMESPACE, STATUS_STORE, status_hash)
      status_hash
    end
  end
end
