# frozen_string_literal: true

module SysaruApp
  class AdminNotificationsController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

    def settings
      model = subscription_model
      render json: {
        push_notifications_enabled: SiteSetting.sysaru_app_push_notifications_enabled,
        push_provider:              SiteSetting.sysaru_app_push_provider,
        push_activated:             SysaruApp::PushLicense.activated?,
        push_status:                SysaruApp::PushLicense.status,
        push_relay_custom_url:      SiteSetting.sysaru_app_push_relay_custom_url,
        push_relay_token_set:       SiteSetting.sysaru_app_push_relay_token.present?,
        push_relay_token_masked:    mask_relay_token(SiteSetting.sysaru_app_push_relay_token),
        stats: {
          total:   model.count,
          ios:     model.where(platform: "ios").count,
          android: model.where(platform: "android").count,
          macos:   model.where(platform: "macos").count,
        },
      }
    end

    def search
      username = params[:username].to_s.strip.downcase
      return render json: { subscriptions: [] } if username.blank?

      user = User.find_by("lower(username) = ?", username)
      return render json: { subscriptions: [] } unless user

      subscriptions = subscription_model
        .where(user_id: user.id)
        .order(created_at: :desc)

      render json: {
        subscriptions: subscriptions.map { |s|
          {
            id:               s.id,
            username:         user.username,
            user_id:          user.id,
            platform:         s.platform,
            token:            mask_token(s.public_send(token_column)),
            application_name: s.application_name,
            created_at:       s.created_at,
          }
        },
      }
    end

    def cleanup
      # Prune subscriptions whose anchoring user-api-key has been revoked or
      # deleted (e.g. the user removed the app authorization). Same prune the
      # daily SysaruPruneOrphanedSubscriptions job runs — see the model method.
      deleted = subscription_model.prune_orphaned_by_user_api_key

      render json: { deleted: deleted }
    end

    def update_settings
      if params.key?(:push_notifications_enabled)
        SiteSetting.sysaru_app_push_notifications_enabled =
          ActiveModel::Type::Boolean.new.cast(params[:push_notifications_enabled])
      end

      if params.key?(:push_provider) && %w[fcm expo].include?(params[:push_provider])
        SiteSetting.sysaru_app_push_provider = params[:push_provider]
      end

      if params.key?(:push_relay_custom_url)
        SiteSetting.sysaru_app_push_relay_custom_url = params[:push_relay_custom_url].to_s.strip
      end

      # Write-only secret. An explicit clear wins; otherwise only update when a
      # non-blank value is submitted (so saving with an empty field never wipes it).
      if ActiveModel::Type::Boolean.new.cast(params[:push_relay_token_clear])
        SiteSetting.sysaru_app_push_relay_token = ""
      elsif params[:push_relay_token].present?
        SiteSetting.sysaru_app_push_relay_token = params[:push_relay_token].to_s.strip
      end

      render json: success_json
    end

    # Activate the push add-on: validates the license against acmanager (which
    # captures + TOFU-locks this forum's egress IP) and auto-populates the Sysaru
    # Relay URL + token on success. This is the "unlock" for the relay section.
    def activate_relay
      result = SysaruApp::PushLicense.activate(params[:license_key])
      if result["active"]
        render json: { active: true, status: result }
      else
        render json: { active: false, error: result["error"], status: result },
               status: :unprocessable_entity
      end
    end

    # Clear the add-on locally (drops the stored status + relay settings). Does
    # not revoke the license at acmanager.
    def clear_relay
      SysaruApp::PushLicense.deactivate
      render json: success_json
    end

    def remove_subscription
      sub = subscription_model.find_by(id: params[:id])

      unless sub
        return render json: {
          error: I18n.t("sysaru_app.errors.subscription_missing"),
          code:  "subscription_missing",
        }, status: :not_found
      end

      sub.destroy
      render json: success_json
    end

    def test_push
      sub = subscription_model.find_by(id: params[:subscription_id])

      unless sub
        return render json: {
          error: I18n.t("sysaru_app.errors.subscription_missing"),
          code:  "subscription_missing",
        }, status: :not_found
      end

      user = User.find_by(id: sub.user_id)
      unless user
        return render json: {
          error: I18n.t("sysaru_app.errors.user_missing"),
          code:  "user_missing",
        }, status: :not_found
      end

      push_sender.notify_user(
        user,
        title: sub.application_name.presence || SiteSetting.title,
        body:  I18n.t("sysaru_app.push.test_body"),
        data:  { notification_type: "test" },
      )

      render json: success_json
    end

    private

    def fcm_provider?
      SiteSetting.sysaru_app_push_provider == "fcm"
    end

    def subscription_model
      fcm_provider? ? FcmSubscription : ExpoSubscription
    end

    def token_column
      fcm_provider? ? :fcm_token : :expo_pn_token
    end

    def push_sender
      fcm_provider? ? SysaruApp::FcmPushSender : SysaruApp::PushSender
    end

    def mask_token(token)
      return token if token.length <= 16
      "#{token[0..11]}...#{token[-4..]}"
    end

    # Masked preview for the relay bearer token: first 4 + last 4, like a
    # licence-key display. Reveals nothing usable about a long random secret.
    def mask_relay_token(token)
      return nil if token.blank?
      return "*" * 8 if token.length <= 8
      "#{token[0..3]}#{"*" * 24}#{token[-4..]}"
    end
  end
end
