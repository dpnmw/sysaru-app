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
        legal: {
          tos_topic_id: resolve_topic_id(SiteSetting.tos_topic_id),
          privacy_topic_id: resolve_topic_id(SiteSetting.privacy_topic_id),
        },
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

      result[:voice_rooms] =
        begin
          defined?(::SysaruMic) && ::SysaruMic.respond_to?(:voice_rooms_ready?) &&
            ::SysaruMic.voice_rooms_ready?
        rescue StandardError
          false
        end

      result
    end

    def self.parse_value(value)
      JSON.parse(value)
    rescue JSON::ParserError
      value
    end

    def self.resolve_topic_id(setting_value)
      id = setting_value.to_i
      return nil unless id > 0
      Topic.exists?(id: id) ? id : nil
    end
  end
end
