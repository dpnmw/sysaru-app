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
        watch_list_sync_enabled: SiteSetting.sysaru_app_watch_list_sync_enabled,
        video_thumbnails_enabled: SiteSetting.sysaru_app_video_thumbnails_enabled,
        video_min_role: SiteSetting.sysaru_app_video_min_role,
        video_role_for_posts: SiteSetting.sysaru_app_video_role_for_posts == true,
        video_role_for_messages: SiteSetting.sysaru_app_video_role_for_messages == true,
        video_max_size_mb: SiteSetting.sysaru_app_video_max_size_mb,
        video_allowed_extensions: SiteSetting.sysaru_app_video_allowed_extensions,
        home_slider: SysaruApp::HomeSlider.for_admin,
        related_topics: SysaruApp::RelatedTopics.for_admin,
        membership_in_profiles: SiteSetting.sysaru_app_membership_in_profiles == true,
        members_notice: SiteSetting.sysaru_app_members_notice == true,
        membership_alerts: SiteSetting.sysaru_app_membership_alerts == true,
        pay_on: SysaruApp::ConfigBuilder.pay_ready?,
        push_license: SysaruApp::PushMembership.push_ready?,
      }
    end

    def update
      brand_key = params[:brand] || "sysaru"

      if params.key?(:home_slider)
        errors = SysaruApp::HomeSlider.update(params[:home_slider])
        return render_json_error(errors, status: 422) if errors.present?
      end

      if params.key?(:related_topics)
        errors = SysaruApp::RelatedTopics.update(params[:related_topics])
        return render_json_error(errors, status: 422) if errors.present?
      end

      if params[:flags].present?
        flags_data = params[:flags]
        flags_data = flags_data.values if flags_data.is_a?(ActionController::Parameters)

        flags_data.each do |flag|
          flag = flag.to_unsafe_h if flag.respond_to?(:to_unsafe_h)
          record = AppConfig.find_or_initialize_by(
            brand_key: brand_key,
            config_type: "feature_flags",
            config_key: flag["config_key"],
          )
          enabled = flag.key?("enabled") ? flag["enabled"] : true
          record.update!(config_value: flag["config_value"], enabled: enabled)
        end
      end

      if params.key?(:watch_list_sync_enabled)
        SiteSetting.sysaru_app_watch_list_sync_enabled =
          ActiveModel::Type::Boolean.new.cast(params[:watch_list_sync_enabled])
      end

      if params.key?(:video_thumbnails_enabled)
        SiteSetting.sysaru_app_video_thumbnails_enabled =
          ActiveModel::Type::Boolean.new.cast(params[:video_thumbnails_enabled])
      end

      if params.key?(:video_min_role)
        val = params[:video_min_role].to_s
        allowed = %w[staff tl4 tl3 tl2 tl1 tl0]
        SiteSetting.sysaru_app_video_min_role = val if allowed.include?(val)
      end

      if params.key?(:video_role_for_posts)
        SiteSetting.sysaru_app_video_role_for_posts =
          ActiveModel::Type::Boolean.new.cast(params[:video_role_for_posts]) == true
      end

      if params.key?(:video_role_for_messages)
        SiteSetting.sysaru_app_video_role_for_messages =
          ActiveModel::Type::Boolean.new.cast(params[:video_role_for_messages]) == true
      end

      if params.key?(:video_max_size_mb)
        mb = params[:video_max_size_mb].to_i
        mb = 1 if mb < 1
        mb = 4096 if mb > 4096
        SiteSetting.sysaru_app_video_max_size_mb = mb
      end

      if params.key?(:video_allowed_extensions)
        raw = params[:video_allowed_extensions].to_s
        cleaned = raw.split(",").map { |e| e.strip.downcase.sub(/\A\./, "") }
                     .reject(&:blank?).uniq.join(",")
        cleaned = "mp4" if cleaned.blank?
        SiteSetting.sysaru_app_video_allowed_extensions = cleaned
      end

      if params.key?(:membership_in_profiles)
        SiteSetting.sysaru_app_membership_in_profiles =
          ActiveModel::Type::Boolean.new.cast(params[:membership_in_profiles]) == true
      end

      if params.key?(:members_notice)
        SiteSetting.sysaru_app_members_notice =
          ActiveModel::Type::Boolean.new.cast(params[:members_notice]) == true
      end

      if params.key?(:membership_alerts)
        SiteSetting.sysaru_app_membership_alerts =
          ActiveModel::Type::Boolean.new.cast(params[:membership_alerts]) == true
      end

      bump_config_version(brand_key)

      render json: success_json.merge(
        home_slider: SysaruApp::HomeSlider.for_admin,
        related_topics: SysaruApp::RelatedTopics.for_admin,
      )
    end

    private

    def bump_config_version(brand_key)
      current = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0
      PluginStore.set("sysaru_app", "config_version:#{brand_key}", current + 1)
    end

  end
end
