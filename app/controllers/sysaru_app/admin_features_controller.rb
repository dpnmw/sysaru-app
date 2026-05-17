# frozen_string_literal: true

module SysaruApp
  class AdminFeaturesController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def index
      brand_key = params[:brand] || "sysaru"
      flags = AppConfig.where(brand_key: brand_key, config_type: "feature_flags").order(:config_key)

      render json: {
        flags: flags.map { |f|
          {
            id: f.id,
            brand_key: f.brand_key,
            config_key: f.config_key,
            config_value: f.config_value,
            enabled: f.enabled,
          }
        },
        video_thumbnails_enabled: SiteSetting.sysaru_app_video_thumbnails_enabled,
        video_min_role: SiteSetting.sysaru_app_video_min_role,
        video_max_size_mb: SiteSetting.sysaru_app_video_max_size_mb,
        video_allowed_extensions: SiteSetting.sysaru_app_video_allowed_extensions,
      }
    end

    def update
      brand_key = params[:brand] || "sysaru"
      licensed = !(defined?(SysaruApp::LicenseChecker) && !SysaruApp::LicenseChecker.licensed?)

      if params[:flags].present?
        flags_data = params[:flags]
        flags_data = flags_data.values if flags_data.is_a?(ActionController::Parameters)

        flags_data.each do |flag|
          flag = flag.to_unsafe_h if flag.respond_to?(:to_unsafe_h)
          # Silently skip all feature flags if locked
          next if defined?(SysaruApp::LicenseChecker) &&
                  SysaruApp::LicenseChecker.config_locked?("feature_flags", flag["config_key"])
          record = AppConfig.find_or_initialize_by(
            brand_key: brand_key,
            config_type: "feature_flags",
            config_key: flag["config_key"],
          )
          enabled = flag.key?("enabled") ? flag["enabled"] : true
          record.update!(config_value: flag["config_value"], enabled: enabled)
        end
      end

      if params.key?(:video_thumbnails_enabled)
        # Silently skip if locked
        unless defined?(SysaruApp::LicenseChecker) &&
               SysaruApp::LicenseChecker.site_setting_locked?("sysaru_app_video_thumbnails_enabled")
          SiteSetting.sysaru_app_video_thumbnails_enabled =
            ActiveModel::Type::Boolean.new.cast(params[:video_thumbnails_enabled])
        end
      end

      if params.key?(:video_min_role)
        unless defined?(SysaruApp::LicenseChecker) &&
               SysaruApp::LicenseChecker.site_setting_locked?("sysaru_app_video_min_role")
          val = params[:video_min_role].to_s
          # Validate against the enum to avoid InvalidParameters from SiteSetting.
          allowed = %w[staff tl4 tl3 tl2 tl1 tl0]
          SiteSetting.sysaru_app_video_min_role = val if allowed.include?(val)
        end
      end

      if params.key?(:video_max_size_mb)
        unless defined?(SysaruApp::LicenseChecker) &&
               SysaruApp::LicenseChecker.site_setting_locked?("sysaru_app_video_max_size_mb")
          mb = params[:video_max_size_mb].to_i
          # Clamp to the bounds declared in settings.yml so a bad client value
          # doesn't surface as a validation error to the admin.
          mb = 1 if mb < 1
          mb = 4096 if mb > 4096
          SiteSetting.sysaru_app_video_max_size_mb = mb
        end
      end

      if params.key?(:video_allowed_extensions)
        unless defined?(SysaruApp::LicenseChecker) &&
               SysaruApp::LicenseChecker.site_setting_locked?("sysaru_app_video_allowed_extensions")
          # Normalize: lowercase, strip leading dots, drop empties, dedupe,
          # rejoin with a single comma. Defaults back to "mp4" if everything
          # the admin entered was rejected.
          raw = params[:video_allowed_extensions].to_s
          cleaned = raw.split(",").map { |e| e.strip.downcase.sub(/\A\./, "") }
                       .reject(&:blank?).uniq.join(",")
          cleaned = "mp4" if cleaned.blank?
          SiteSetting.sysaru_app_video_allowed_extensions = cleaned
        end
      end

      bump_config_version(brand_key)

      render json: success_json
    end

    private

    def bump_config_version(brand_key)
      current = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0
      PluginStore.set("sysaru_app", "config_version:#{brand_key}", current + 1)
    end

  end
end
