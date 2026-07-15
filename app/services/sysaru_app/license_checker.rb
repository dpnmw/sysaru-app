# frozen_string_literal: true

module SysaruApp
  # Server-side, per-forum license validation against acmanager's /api/check.
  # The APP never calls this — it only ever sees the derived SysaruAppEngine flag.
  # Fail-closed: any uncertainty resolves to "not licensed".
  module LicenseChecker
    NAMESPACE    = "sysaru_app"
    KEY_STORE    = "license_key"
    STATUS_STORE = "license_status"
    CACHE_TTL    = 86_400 # 24h — mirrors the app-side config cache cadence

    module_function

    def store
      PluginStore
    end

    def license_key
      store.get(NAMESPACE, KEY_STORE)
    end

    def licensed?
      check["active"] == true
    end

    # Returns the cached status unless stale or force: true.
    def status(force: false)
      check(force: force)
    end

    def activate(key)
      key = key.to_s.strip
      store.set(NAMESPACE, KEY_STORE, key) if key.present?
      check(force: true)
    end

    def reset
      store.remove(NAMESPACE, KEY_STORE)
      store.remove(NAMESPACE, STATUS_STORE)
      inactive("reset")
    end

    def check(force: false)
      cached = store.get(NAMESPACE, STATUS_STORE)
      return cached if !force && cached.is_a?(Hash) && fresh?(cached)

      key = license_key
      return inactive("no_key") if key.blank?

      domain = forum_domain
      return inactive("local_domain") if local_domain?(domain)

      result = remote_check(key, domain)
      if result.nil?
        # Network/parse failure → keep last-known-good if it was active, else inactive.
        return cached.is_a?(Hash) && cached["active"] ? cached : inactive("unreachable")
      end

      store.set(NAMESPACE, STATUS_STORE, result)
      result
    end

    def fresh?(cached)
      ts = cached["checked_at"]
      return false if ts.blank?
      Time.parse(ts) > CACHE_TTL.seconds.ago
    rescue ArgumentError, TypeError
      false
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

    def check_url
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      "#{base}/api/check"
    end

    def remote_check(key, domain)
      url   = check_url
      slug  = SiteSetting.sysaru_app_license_product_slug
      nonce = SecureRandom.hex(16)
      body  = { license_key: key, domain: domain, product: slug, nonce: nonce }.to_json

      response =
        Excon.post(
          url,
          body: body,
          headers: {
            "Content-Type" => "application/json",
          },
          connect_timeout: 5,
          read_timeout: 5,
          write_timeout: 5,
        )
      return nil unless response.status == 200

      data = JSON.parse(response.body)
      return nil unless verify_signature(data, nonce, key)

      {
        "active" => data["active"] == true,
        "status" => data["status"].to_s,
        "tier" => data["tier"],
        "expires_at" => data["expires_at"],
        "error" => data["error"],
        "checked_at" => Time.now.utc.iso8601,
        "license_key_masked" => mask(key),
      }
    rescue Excon::Error, JSON::ParserError, SocketError
      nil
    end

    # Recompute HMAC over "nonce|status|active(1/0)|expires_at" keyed on the
    # license key. MUST match acmanager check.php $signData order exactly.
    def verify_signature(data, nonce, key)
      return false if data["signature"].blank? || data["nonce"] != nonce

      active = data["active"] == true ? "1" : "0"
      sign_data = "#{nonce}|#{data["status"]}|#{active}|#{data["expires_at"]}"
      expected = OpenSSL::HMAC.hexdigest("SHA256", key, sign_data)
      ActiveSupport::SecurityUtils.secure_compare(expected, data["signature"].to_s)
    end

    def mask(key)
      return nil if key.blank?

      key.length > 8 ? "#{key[0, 4]}…#{key[-4, 4]}" : key
    end

    def inactive(reason)
      {
        "active" => false,
        "status" => "inactive",
        "tier" => nil,
        "expires_at" => nil,
        "checked_at" => Time.now.utc.iso8601,
        "license_key_masked" => mask(license_key),
        "reason" => reason,
      }
    end
  end
end
