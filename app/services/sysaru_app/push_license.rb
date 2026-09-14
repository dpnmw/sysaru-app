# frozen_string_literal: true

module SysaruApp
  module PushLicense
    NAMESPACE    = "sysaru_app"
    KEY_STORE    = "push_license_key"
    STATUS_STORE = "push_status"
    QUOTA_STORE  = "push_quota"

    module_function

    def store
      PluginStore
    end

    def activated?
      st = store.get(NAMESPACE, STATUS_STORE)
      st.is_a?(Hash) && st["active"] == true
    end

    # Relay details exist in acmanager (or the status predates the flag, which
    # counts as provisioned so upgrades don't pause working forums).
    def provisioned?
      st = store.get(NAMESPACE, STATUS_STORE)
      return false unless st.is_a?(Hash) && st["active"] == true
      st["provisioned"] != false
    end

    # Active license still waiting on its relay: the hourly re-check window.
    def pending_provisioning?
      activated? && !provisioned?
    end

    # Self hosted delivery: the forum sends to a relay its owner runs, with no
    # licence involved. This cannot be used to skip paying for Sysaru push: a
    # relay can only deliver for an app whose Apple and Firebase keys it holds,
    # so a self hosted relay only ever reaches the owner's own Branded App.
    def self_hosted?
      SiteSetting.sysaru_app_push_relay_mode == "custom"
    end

    def self_hosted_url_saved?
      usable_relay_url?(SiteSetting.sysaru_app_push_relay_custom_url)
    end

    def self_hosted_ready?
      self_hosted? && self_hosted_url_saved?
    end

    # Whether push may be switched on at all. Managed delivery needs an active
    # licence; self hosted delivery needs a saved relay address instead.
    def delivery_ready?
      self_hosted? ? self_hosted_ready? : activated?
    end

    def status
      st = store.get(NAMESPACE, STATUS_STORE)
      st.is_a?(Hash) ? st : { "active" => false }
    end

    def activate(license_key)
      key = license_key.to_s.strip
      return failure("no_key") if key.blank?

      domain = forum_domain
      return failure("local_domain") if local_domain?(domain)

      result = remote_activate(key, domain)
      return failure("unreachable") if result.nil?
      return persist(failure(result["error"])) if result["error"]

      # Only adopt a relay_url the server actually sent, AND only when it names
      # a host. A refresh that omits it (as happened 2026-08-25: active licence,
      # relay_url nil) must not blank the working URL and silently kill every
      # push; neither must a hostless string like "https://", which is what a
      # server concatenating an empty subdomain sends and which is non-blank
      # enough to pass a presence check. Either way the default stands.
      if usable_relay_url?(result["relay_url"])
        SiteSetting.sysaru_app_push_relay_provisioned_url = result["relay_url"].to_s.strip
      end
      if result["relay_pass"].present?
        SiteSetting.sysaru_app_push_relay_provisioned_token = result["relay_pass"].to_s.strip
      end
      store.set(NAMESPACE, KEY_STORE, key)

      persist({
        "active"             => result["active"] == true,
        # License valid but relay not yet provisioned in acmanager: the admin
        # UI shows "relay pending" and the sender holds fire until this flips.
        "provisioned"        => result["provisioned"] != false,
        "relay_url"          => result["relay_url"],
        "expires_at"         => result["expires_at"],
        "ip_mismatch"        => result["ip_mismatch"] == true,
        "license_key_masked" => mask(key),
        "checked_at"         => Time.now.utc.iso8601,
      })
    end

    def refresh
      key = store.get(NAMESPACE, KEY_STORE).to_s.strip
      activate(key) if key.present?
    end

    # Last known daily-allowance snapshot, refreshed hourly by
    # Jobs::SysaruPushQuotaRefresh. Read-only and purely informational: nothing
    # refuses a send at the limit. The allowance is contractual, and a forum that
    # runs past it is paused by hand at the portal, so this is a number to watch
    # rather than a countdown to a cut-off.
    def quota
      q = store.get(NAMESPACE, QUOTA_STORE)
      q.is_a?(Hash) ? q : {}
    end

    # Ask acmanager for the current usage. Cheap, read-only, and failures are
    # swallowed: a quota display that is an hour stale is fine, and it must
    # never interfere with delivery.
    def refresh_quota
      key = store.get(NAMESPACE, KEY_STORE).to_s.strip
      return { } if key.blank?

      domain = forum_domain
      return { } if local_domain?(domain)

      response =
        Excon.post(
          quota_url,
          body: { license_key: key, domain: domain }.to_json,
          headers: { "Content-Type" => "application/json" },
          connect_timeout: 5,
          read_timeout: 5,
          write_timeout: 5,
        )
      return quota unless response.status == 200

      data = JSON.parse(response.body) rescue nil

      # A 200 is not proof of an answer. A missing rewrite on the portal served
      # this endpoint's HTML landing page with a 200, which parsed to nothing and
      # was then stored as a snapshot of zeros — so the admin tab showed a working
      # quota of nought rather than saying it could not reach anything. Require a
      # field only the real endpoint returns.
      return quota unless data.is_a?(Hash) && data.key?("plan")

      snapshot = {
        "active"       => data["active"] == true,
        "paused"       => data["paused"] == true,
        "plan"         => data["plan"],
        "sends_today"  => data["sends_today"].to_i,
        "daily_limit"  => data["daily_limit"],
        "remaining"    => data["remaining"],
        "percent_used" => data["percent_used"],
        "sends_30d"    => data["sends_30d"].to_i,
        "devices_30d"  => data["devices_30d"].to_i,
        "checked_at"   => Time.now.utc.iso8601,
      }
      store.set(NAMESPACE, QUOTA_STORE, snapshot)
      snapshot
    rescue Excon::Error, JSON::ParserError, SocketError
      # Keep the last good reading rather than replacing it with nothing. An
      # hour-old number is useful; a blank one reads as "you have no quota".
      quota
    end

    # Removes the managed licence only. A forum on self hosted delivery never
    # needed one, so clearing a leftover key must not switch its push off or
    # move it back to managed mode.
    def deactivate
      store.remove(NAMESPACE, STATUS_STORE)
      store.remove(NAMESPACE, KEY_STORE)
      store.remove(NAMESPACE, QUOTA_STORE)
      SiteSetting.sysaru_app_push_relay_provisioned_url = ""
      SiteSetting.sysaru_app_push_relay_provisioned_token = ""
      SiteSetting.sysaru_app_push_notifications_enabled = false unless self_hosted?
      { "active" => false }
    end

    # A relay URL is usable only if it parses to an http(s) URL with a host.
    def usable_relay_url?(value)
      candidate = value.to_s.strip
      return false if candidate.blank?

      uri = URI.parse(candidate)
      %w[http https].include?(uri.scheme) && uri.host.present?
    rescue URI::InvalidURIError
      false
    end

    def activate_url
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      "#{base}/api/push/activate"
    end

    def quota_url
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      "#{base}/api/push/quota"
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
          # Missing (legacy acmanager) counts as provisioned so an old server
          # that omits the flag doesn't strand forums in pending forever.
          "provisioned" => data["provisioned"] != false,
          "ip_mismatch" => data["ip_mismatch"] == true,
        }
      else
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
