# frozen_string_literal: true

module SysaruApp
  class PushController < SysaruApp::ApplicationController

    def subscribe
      unless SiteSetting.sysaru_app_push_notifications_enabled
        return render json: { error: I18n.t("sysaru_app.errors.push_disabled") },
                      status: :unprocessable_entity
      end

      token    = params.require(:push_notifications_token)
      platform = params.require(:platform)

      unless %w[ios android macos].include?(platform)
        return render json: { error: I18n.t("sysaru_app.errors.invalid_platform") },
                      status: :unprocessable_entity
      end

      application_name = params[:application_name].presence || "Sysaru"

      PushSubscription.where(device_token: token).destroy_all

      subscription = PushSubscription.create!(
        user_id:            current_user.id,
        device_token:          token,
        platform:           platform,
        application_name:   application_name,
        brand_key:          "sysaru",
        user_api_key_id:    current_user_api_key_id,
      )

      render json: { device_token: subscription.device_token,
                     user_id:   subscription.user_id }
    end

    def unsubscribe
      token = params.require(:push_notifications_token)

      PushSubscription
        .where(device_token: token, user_id: current_user.id)
        .destroy_all

      render json: success_json
    end

    private

    def current_user_api_key_id
      raw = request.env[Auth::DefaultCurrentUserProvider::USER_API_KEY]
      return nil if raw.blank?

      UserApiKey.with_key(raw).pick(:id)
    rescue StandardError
      nil
    end
  end
end
