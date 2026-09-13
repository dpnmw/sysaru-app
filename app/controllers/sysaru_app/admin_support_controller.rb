# frozen_string_literal: true

module SysaruApp
  # Backs the Support tab. The plugin is free, so there is no licence here:
  # only the telemetry switch and a version check against the public repo.
  # The push relay licence lives in AdminNotificationsController.
  class AdminSupportController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    REPO = "dpnmw/sysaru-app"
    LATEST_CACHE_KEY = "sysaru_app_latest_release"
    LATEST_TTL = 6.hours

    def status
      render json: {
               telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled,
               version: installed_version,
               latest_version: latest_version,
               repo_url: "https://github.com/#{REPO}",
             }
    end

    def update_telemetry
      SiteSetting.sysaru_app_telemetry_enabled =
        ActiveModel::Type::Boolean.new.cast(params[:telemetry_enabled])
      render json: { telemetry_enabled: SiteSetting.sysaru_app_telemetry_enabled }
    end

    private

    def installed_version
      plugin = Discourse.plugins.find { |p| p.metadata.name == "sysaru-app" }
      plugin&.metadata&.version || "unknown"
    end

    # Latest release tag on GitHub, cached so opening the tab does not hit the
    # API every time. nil when the repo is unreachable or has no releases; the
    # tab shows "Unavailable" and links to the repo instead of guessing.
    def latest_version
      Discourse.cache.fetch(LATEST_CACHE_KEY, expires_in: LATEST_TTL) { fetch_latest_version }
    rescue StandardError
      nil
    end

    def fetch_latest_version
      response =
        Excon.get(
          "https://api.github.com/repos/#{REPO}/releases/latest",
          headers: {
            "Accept" => "application/vnd.github+json",
            "User-Agent" => "SysaruApp/#{installed_version}",
          },
          connect_timeout: 3,
          read_timeout: 5,
        )
      return nil unless response.status == 200

      tag = JSON.parse(response.body)["tag_name"].to_s
      tag.blank? ? nil : tag.delete_prefix("v")
    rescue Excon::Error, JSON::ParserError, SocketError
      nil
    end
  end
end
