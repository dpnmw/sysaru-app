# frozen_string_literal: true

module SysaruApp
  # Server-side client for acmanager's /api/team/* endpoints — the ONLY
  # external service this plugin talks to for team access. acmanager proxies
  # member management to the entitlement server; this plugin never learns that
  # server's location. Authentication is license_key + this forum's hostname
  # (POST-only so the key never lands in URL/access logs).
  class TeamAccessClient
    TIMEOUT = 10 # seconds
    STORE_KEY = "team_access"

    Result = Struct.new(:ok, :status, :body, keyword_init: true) do
      def error = body.is_a?(Hash) ? body["error"] : nil
    end

    def self.state
      PluginStore.get(SysaruApp::PLUGIN_NAME, STORE_KEY) || {}
    end

    def self.save_state(hash)
      PluginStore.set(SysaruApp::PLUGIN_NAME, STORE_KEY, hash)
    end

    def self.clear_state
      PluginStore.remove(SysaruApp::PLUGIN_NAME, STORE_KEY)
    end

    def initialize(license_key)
      @license_key = license_key.to_s.strip
      @domain = Discourse.current_hostname.to_s.downcase
    end

    def activate
      post("activate")
    end

    def members
      post("members/list")
    end

    def add_member(email)
      post("members/add", email: email)
    end

    def remove_member(email)
      post("members/remove", email: email)
    end

    private

    def post(action, extra = {})
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      return Result.new(ok: false, status: 0, body: { "error" => "not_configured" }) if base.blank?

      uri = URI.parse("#{base}/api/team/#{action}")
      req = Net::HTTP::Post.new(uri)
      req["Content-Type"] = "application/json"
      req.body = { license_key: @license_key, domain: @domain }.merge(extra).to_json

      res =
        Net::HTTP.start(
          uri.host,
          uri.port,
          use_ssl: uri.scheme == "https",
          open_timeout: TIMEOUT,
          read_timeout: TIMEOUT,
        ) { |http| http.request(req) }

      body =
        begin
          JSON.parse(res.body.to_s)
        rescue JSON::ParserError
          {}
        end
      Result.new(ok: res.code.to_i == 200, status: res.code.to_i, body: body)
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp] team access request '#{action}' failed: #{e.class}: #{e.message}")
      Result.new(ok: false, status: 0, body: { "error" => "network" })
    end
  end
end
