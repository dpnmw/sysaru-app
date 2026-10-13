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

    # Provisioned unless the stored status says otherwise.
    def provisioned?
      st = store.get(NAMESPACE, STATUS_STORE)
      return false unless st.is_a?(Hash) && st["active"] == true
      st["provisioned"] != false
    end

    # Active, but not provisioned yet.
    def pending_provisioning?
      activated? && !provisioned?
    end

    # Self hosted delivery: this forum's own saved address and token.
    def self_hosted?
      SiteSetting.sysaru_app_push_relay_mode == "custom"
    end

    def self_hosted_url_saved?
      usable_relay_url?(SiteSetting.sysaru_app_push_relay_custom_url)
    end

    def self_hosted_ready?
      self_hosted? && self_hosted_url_saved?
    end

    # Whether push may be switched on at all.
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

      # Keep what is stored unless a usable value came back.
      if usable_relay_url?(result["relay_url"])
        SiteSetting.sysaru_app_push_relay_provisioned_url = result["relay_url"].to_s.strip
      end
      if result["relay_pass"].present?
        SiteSetting.sysaru_app_push_relay_provisioned_token = result["relay_pass"].to_s.strip
      end
      store.set(NAMESPACE, KEY_STORE, key)

      persist({
        "active"             => result["active"] == true,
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

    # Last stored allowance snapshot. Display only; nothing here blocks a send.
    def quota
      q = store.get(NAMESPACE, QUOTA_STORE)
      q.is_a?(Hash) ? q : {}
    end

    # Refresh the allowance snapshot. Failures are swallowed.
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

      # A 200 is not proof of an answer: require a known field before storing.
      return quota unless data.is_a?(Hash) && data.key?("plan")

      snapshot = {
        "active"       => data["active"] == true,
        "paused"       => data["paused"] == true,
        "plan"         => data["plan"],
        "sends_today"  => data["sends_today"].to_i,
        "daily_limit"  => data["daily_limit"],
        "remaining"    => data["remaining"],
        "percent_used" => data["percent_used"],
        "sends_month"  => data["sends_month"].to_i,
        "monthly_limit" => data["monthly_limit"],
        "monthly_remaining" => data["monthly_remaining"],
        "monthly_percent_used" => data["monthly_percent_used"],
        "sends_30d"    => data["sends_30d"].to_i,
        "devices_30d"  => data["devices_30d"].to_i,
        "checked_at"   => Time.now.utc.iso8601,
      }
      store.set(NAMESPACE, QUOTA_STORE, snapshot)
      snapshot
    rescue Excon::Error, JSON::ParserError, SocketError
      # Keep the last good reading.
      quota
    end

    # Clears the stored key, status and snapshot.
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
      base = SiteSetting.sysaru_app_service_url.to_s.chomp("/")
      "#{base}/api/push/activate"
    end

    def quota_url
      base = SiteSetting.sysaru_app_service_url.to_s.chomp("/")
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
          # A missing flag counts as provisioned.
          "provisioned" => data["provisioned"] != false,
          "ip_mismatch" => data["ip_mismatch"] == true,
        }
      elsif [400, 401].include?(response.status)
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
