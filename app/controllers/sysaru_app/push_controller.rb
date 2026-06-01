# frozen_string_literal: true

module SysaruApp
  class PushController < SysaruApp::ApplicationController
    # Inherits ensure_logged_in and ensure_enabled! from ApplicationController.
    # No skip_before_action calls — none are needed or safe on Rails 8.

    def subscribe
      unless SiteSetting.sysaru_app_push_notifications_enabled
        return render json: { error: I18n.t("sysaru_app.errors.push_disabled") },
                      status: :unprocessable_entity
      end

      token    = params.require(:push_notifications_token)
      platform = params.require(:platform)

      unless %w[ios android].include?(platform)
        return render json: { error: I18n.t("sysaru_app.errors.invalid_platform") },
                      status: :unprocessable_entity
      end

      application_name = params[:application_name].presence || "DOMNiQ"

      if fcm_provider?
        # Token belongs to exactly one user. Remove any prior registration.
        FcmSubscription.where(fcm_token: token).destroy_all

        subscription = FcmSubscription.create!(
          user_id:            current_user.id,
          fcm_token:          token,
          platform:           platform,
          application_name:   application_name,
          brand_key:          "sysaru",
          user_auth_token_id: current_user.user_auth_tokens&.last&.id,
        )

        render json: { fcm_token: subscription.fcm_token,
                       user_id:   subscription.user_id }
      else
        experience_id = params[:experience_id].to_s

        ExpoSubscription.where(expo_pn_token: token).destroy_all

        subscription = ExpoSubscription.create!(
          user_id:            current_user.id,
          expo_pn_token:      token,
          platform:           platform,
          application_name:   application_name,
          experience_id:      experience_id,
          brand_key:          "sysaru",
          user_auth_token_id: current_user.user_auth_tokens&.last&.id,
        )

        render json: { expo_pn_token: subscription.expo_pn_token,
                       user_id:       subscription.user_id }
      end
    end

    def unsubscribe
      token = params.require(:push_notifications_token)

      if fcm_provider?
        FcmSubscription
          .where(fcm_token: token, user_id: current_user.id)
          .destroy_all
      else
        ExpoSubscription
          .where(expo_pn_token: token, user_id: current_user.id)
          .destroy_all
      end

      render json: success_json
    end

    private

    def fcm_provider?
      SiteSetting.sysaru_app_push_provider == "fcm"
    end
  end
end
