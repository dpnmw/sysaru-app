# frozen_string_literal: true

module SysaruApp
  class ConfigBuilder
    def self.build(brand_key)
      configs = AppConfig.where(brand_key: brand_key)

      version = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0

      result = {
        version: version,
        generated_at: Time.current.iso8601,
        brand: brand_key,
        feature_flags: {},
        # No `legal` block. It used to carry the TOS and Privacy topic IDs,
        # resolved from Discourse's hidden site settings, so the app could
        # fetch those topics. The app reads core's own rendered /tos,
        # /privacy and /guidelines pages now, which works with or without
        # this plugin, so the IDs were a longer road to the same post.
        video_upload: {
          enabled: SiteSetting.sysaru_app_video_thumbnails_enabled,
          min_role: SiteSetting.sysaru_app_video_min_role,
          max_size_mb: SiteSetting.sysaru_app_video_max_size_mb,
          allowed_extensions: SiteSetting.sysaru_app_video_allowed_extensions,
        },
      }

      configs.order(:config_type, :position).each do |config|
        value = parse_value(config.config_value)

        case config.config_type
        when "feature_flags"
          result[:feature_flags][config.config_key] = value
        end
      end

      result[:feature_flags]["SysaruAppEngine"] =
        begin
          SysaruApp::LicenseChecker.licensed? ? "syslic" : "sysunl"
        rescue StandardError
          "sysunl"
        end

      # Voice Rooms availability. Sysaru Vox is the only backend the app
      # talks to now, so it is the only thing asked.
      result[:voice_rooms] = vox_ready?

      # Cinema+ playlist sync. The app hides its Sync control unless this is
      # true, so a forum that has not turned it on never shows a button that
      # would 404.
      result[:cinema_sync] = SiteSetting.sysaru_app_cinema_sync_enabled

      # Native login. Off unless the forum owner asked for it, so installing
      # the plugin no longer changes how people sign in, and off regardless
      # while DiscourseConnect or a social provider is on, because those only
      # work in a browser (see SysaruApp::NativeLogin). The app reads this
      # before it picks a login screen; the endpoints enforce it too.
      result[:native_login] = SysaruApp::NativeLogin.available?

      # Whether sysaru://auth_redirect is whitelisted here. The app sends the
      # browser flow's redirect on that scheme only when this is true and falls
      # back to discourse://, which every site allows, otherwise. A forum on an
      # older plugin build says false and keeps working.
      result[:app_scheme_redirect] = SysaruApp::NativeLogin.app_scheme_redirect_allowed?

      # Email code login and code signup. Each is the product of the plugin's
      # switch and core's own gates (see SysaruApp::LoginCode), so the app gets
      # one answer and never has to know about core's upcoming change.
      result[:login_code] = SysaruApp::LoginCode.available?
      result[:login_code_signup] = SysaruApp::LoginCode.signup_available?

      result
    end

    def self.vox_ready?
      return false unless defined?(::SysaruVox)
      return false unless SiteSetting.respond_to?(:sysaru_vox_enabled)
      return false unless SiteSetting.sysaru_vox_enabled
      ::SysaruVox::Livekit.configured?
    rescue StandardError
      false
    end

    def self.parse_value(value)
      JSON.parse(value)
    rescue JSON::ParserError
      value
    end
  end
end
