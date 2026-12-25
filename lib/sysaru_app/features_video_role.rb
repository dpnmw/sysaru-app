# frozen_string_literal: true

module ::SysaruApp
  module FeaturesVideoRole
    ROLES = %w[staff tl4 tl3 tl2 tl1 tl0].freeze
    ACTIONS = %i[create generate_presigned_put create_multipart].freeze
    POST_TYPE = "composer"
    CHAT_TYPE = "chat-composer"

    def self.refusal(controller)
      evaluate(controller)
    rescue StandardError => e
      log_fault(e)
      nil
    end

    def self.evaluate(controller)
      return unless SiteSetting.sysaru_app_enabled
      return unless SiteSetting.sysaru_app_video_thumbnails_enabled
      return unless controller.is_user_api?

      user = controller.current_user
      return unless user

      params = controller.params
      action = controller.action_name.to_sym
      name = file_name(params, action)
      return if name.blank? || !FileHelper.is_supported_video?(name)

      kind = kind_for(upload_type(params, action), params[:for_private_message])
      return unless kind
      return unless applies_to?(kind)
      return if meets_min_role?(user, SiteSetting.sysaru_app_video_min_role)

      I18n.t("sysaru_app.errors.video_role")
    end

    def self.meets_min_role?(user, role)
      return false unless user
      return true if user.staff?

      role = role.to_s
      return false if role == "staff" || !ROLES.include?(role)

      user.trust_level.to_i >= role.delete_prefix("tl").to_i
    end

    def self.kind_for(upload_type, for_private_message)
      type = upload_type.to_s.parameterize(separator: "_").tr("_", "-")
      return :chat if type == CHAT_TYPE
      return unless type == POST_TYPE

      for_private_message.to_s == "true" ? :message : :post
    end

    def self.applies_to?(kind)
      if kind == :post
        SiteSetting.sysaru_app_video_role_for_posts
      else
        SiteSetting.sysaru_app_video_role_for_messages
      end
    end

    def self.upload_type(params, action)
      case action
      when :generate_presigned_put
        params[:type]
      when :create_multipart
        params[:upload_type]
      else
        params[:upload_type].presence || params[:type]
      end
    end

    def self.file_name(params, action)
      return text(params[:file_name]) unless action == :create

      file = params[:file] || Array(params[:files]).first
      return text(file.original_filename) if file.respond_to?(:original_filename)

      url = text(params[:url])
      url.present? ? File.basename(URI.parse(url).path.to_s) : nil
    end

    def self.text(value)
      value.is_a?(String) ? value.strip : nil
    end

    def self.log_fault(error)
      Rails.logger.error("[SysaruApp] video role check failed, upload allowed: #{error.class}: #{error.message}")
    rescue StandardError
      nil
    end
  end
end
