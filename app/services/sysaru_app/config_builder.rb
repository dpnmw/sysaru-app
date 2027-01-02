# frozen_string_literal: true

module SysaruApp
  class ConfigBuilder
    def self.build(brand_key, guardian = nil)
      configs = AppConfig.where(brand_key: brand_key)

      version = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0

      result = {
        version: version,
        generated_at: Time.current.iso8601,
        brand: brand_key,
        feature_flags: {},
        # No `legal` block: core's own /tos, /privacy and /guidelines pages
        # render those documents, with or without this plugin.
        video_upload: {
          enabled: SiteSetting.sysaru_app_video_thumbnails_enabled,
          min_role: SiteSetting.sysaru_app_video_min_role,
          role_for_posts: SiteSetting.sysaru_app_video_role_for_posts == true,
          role_for_messages: SiteSetting.sysaru_app_video_role_for_messages == true,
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

      # Voice Rooms availability.
      result[:voice_rooms] = vox_ready?

      # Watch Mode playlist sync, off unless the forum turned it on.
      result[:watch_list_sync] = SiteSetting.sysaru_app_watch_list_sync_enabled
      # Older clients read the previous key name.
      result[:cinema_sync] = result[:watch_list_sync]

      # Native login. Off unless the forum asked for it, and off regardless
      # while DiscourseConnect or a social provider is on, because those only
      # work in a browser (see SysaruApp::NativeLogin). The endpoints enforce
      # this too.
      result[:native_login] = SysaruApp::NativeLogin.available?

      # Whether sysaru://auth_redirect is in core's allowed redirects. False
      # is a valid answer: discourse:// is allowed on every site.
      result[:app_scheme_redirect] = SysaruApp::NativeLogin.app_scheme_redirect_allowed?

      # Email code login and code signup, each the product of the plugin's
      # switch and core's own gates (see SysaruApp::LoginCode).
      result[:login_code] = SysaruApp::LoginCode.available?
      result[:login_code_signup] = SysaruApp::LoginCode.signup_available?

      result[:home_slider] = SysaruApp::HomeSlider.for_reader(guardian || Guardian.new)

      result[:related_topics] = SysaruApp::RelatedTopics.for_reader

      result[:membership_profiles] = membership_profiles?

      result
    end

    def self.pay_ready?
      return false unless defined?(::SysaruPay)
      return false unless SiteSetting.respond_to?(:sysaru_pay_enabled)
      SiteSetting.sysaru_pay_enabled == true
    rescue StandardError
      false
    end

    def self.membership_profiles?
      pay_ready? && SiteSetting.sysaru_app_membership_in_profiles == true
    rescue StandardError
      false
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
