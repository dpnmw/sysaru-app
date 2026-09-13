# frozen_string_literal: true

module Jobs
  class SysaruHeartbeat < ::Jobs::Scheduled
    every 1.week

    def execute(args)
      return unless SiteSetting.sysaru_app_enabled
      return unless SiteSetting.sysaru_app_telemetry_enabled

      payload = {
        site_url: Discourse.base_url,
        plugin: "sysaru-app",
        plugin_version: plugin_version,
        platform: "discourse",
        platform_version: Discourse::VERSION::STRING,
        # The plugin is free; "licensed" now means the push relay is active,
        # which is the only licence the plugin holds.
        licensed: SysaruApp::PushLicense.activated?,
        total_users: User.real.count,
        active_users_30d: User.real.where("last_seen_at > ?", 30.days.ago).count,
      }

      begin
        response = Excon.post(
          telemetry_url,
          body: payload.to_json,
          headers: {
            "Content-Type" => "application/json",
            "User-Agent" => "SysaruMobileApp/#{payload[:plugin_version]}",
          },
          connect_timeout: 5,
          read_timeout: 10,
        )

        Rails.logger.info("[SysaruApp] Heartbeat sent (#{response.status})")
      rescue Excon::Error, SocketError => e
        Rails.logger.warn("[SysaruApp] Heartbeat failed: #{e.message}")
      end
    end

    private

    def telemetry_url
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      "#{base}/api/telemetry/heartbeat"
    end

    def plugin_version
      plugin = Discourse.plugins.find { |p| p.metadata.name == "sysaru-app" }
      plugin&.metadata&.version || "unknown"
    end
  end
end
