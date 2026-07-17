# frozen_string_literal: true

module SysaruApp
  class AdminNotificationsController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

    def settings
      model = subscription_model
      render json: {
        push_notifications_enabled: SiteSetting.sysaru_app_push_notifications_enabled,
        push_activated:             SysaruApp::PushLicense.activated?,
        # Strip the provisioned relay_url — the managed address stays hidden.
        push_status:                SysaruApp::PushLicense.status.except("relay_url"),
        # Relay delivery: "provisioned" (managed URL, hidden) vs "custom" (admin's
        # own URL). The provisioned URL is deliberately NOT exposed to the client.
        push_relay_mode:            SiteSetting.sysaru_app_push_relay_mode,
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
        requested =
          ActiveModel::Type::Boolean.new.cast(params[:push_notifications_enabled])
        # Push can only be ENABLED once the service is activated; disabling is
        # always allowed. Prevents turning push on with no relay behind it.
        SiteSetting.sysaru_app_push_notifications_enabled =
          requested && SysaruApp::PushLicense.activated?
      end

      if params.key?(:push_relay_mode)
        mode = params[:push_relay_mode].to_s
        SiteSetting.sysaru_app_push_relay_mode =
          %w[provisioned custom].include?(mode) ? mode : "provisioned"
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

    def subscription_model
      FcmSubscription
    end

    def token_column
      :fcm_token
    end

    def push_sender
      SysaruApp::FcmPushSender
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
