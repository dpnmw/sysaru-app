# frozen_string_literal: true

module SysaruApp
  class AdminNotificationsController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

    def settings
      model = subscription_model
      render json: {
        push_notifications_enabled: SiteSetting.sysaru_app_push_notifications_enabled,
        push_activated:             SysaruApp::PushLicense.activated?,
        # Managed: an active licence. Self hosted: a saved relay address.
        push_available:             SysaruApp::PushLicense.delivery_ready?,
        # false = license valid but relay still being provisioned in acmanager;
        # the UI shows "relay pending" and offers Check now (relay/recheck).
        push_provisioned:           SysaruApp::PushLicense.provisioned?,
        # Daily allowance snapshot, refreshed hourly from acmanager. Advisory
        # only: the relay enforces the ceiling, this just lets the admin see it
        # coming. Empty hash until the first successful fetch.
        push_quota:                 SysaruApp::PushLicense.quota,
        push_status:                SysaruApp::PushLicense.status.except("relay_url"),
        push_relay_mode:            SiteSetting.sysaru_app_push_relay_mode,
        # Flags only. The saved relay address and token never reach the page,
        # so a screenshot of the tab exposes neither.
        push_relay_custom_url_set:  SysaruApp::PushLicense.self_hosted_url_saved?,
        push_relay_token_set:       SiteSetting.sysaru_app_push_relay_token.present?,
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
      deleted = subscription_model.prune_orphaned_by_user_api_key
      SysaruApp::DailyStat.increment!("push_tokens_removed", deleted.to_i)

      render json: { deleted: deleted }
    end

    def update_settings
      # Delivery settings first, so the enable check below sees the mode and
      # relay address this same request saved.
      if params.key?(:push_relay_mode)
        mode = params[:push_relay_mode].to_s
        SiteSetting.sysaru_app_push_relay_mode =
          %w[provisioned custom].include?(mode) ? mode : "provisioned"
      end

      if params.key?(:push_relay_custom_url)
        SiteSetting.sysaru_app_push_relay_custom_url = params[:push_relay_custom_url].to_s.strip
      end

      if ActiveModel::Type::Boolean.new.cast(params[:push_relay_token_clear])
        SiteSetting.sysaru_app_push_relay_token = ""
      elsif params[:push_relay_token].present?
        SiteSetting.sysaru_app_push_relay_token = params[:push_relay_token].to_s.strip
      end

      ready = SysaruApp::PushLicense.delivery_ready?

      if params.key?(:push_notifications_enabled)
        requested =
          ActiveModel::Type::Boolean.new.cast(params[:push_notifications_enabled])
        SiteSetting.sysaru_app_push_notifications_enabled = requested && ready
      end

      # Switching to a mode that cannot deliver (managed with no licence, or
      # self hosted with no address) must not leave push on and silent.
      SiteSetting.sysaru_app_push_notifications_enabled = false unless ready

      render json: success_json.merge(
        push_notifications_enabled: SiteSetting.sysaru_app_push_notifications_enabled,
        push_available:             ready,
        push_relay_custom_url_set:  SysaruApp::PushLicense.self_hosted_url_saved?,
        push_relay_token_set:       SiteSetting.sysaru_app_push_relay_token.present?,
      )
    end

    def activate_relay
      result = SysaruApp::PushLicense.activate(params[:license_key])
      if result["active"]
        render json: { active: true, status: result }
      else
        render json: { active: false, error: result["error"], status: result },
               status: :unprocessable_entity
      end
    end

    # Check now: re-runs the stored-key activation against acmanager. Used by
    # the pending-provisioning banner; harmless whenever else it is pressed
    # (same idempotent call the hourly and nightly jobs make).
    def recheck_relay
      SysaruApp::PushLicense.refresh
      render json: {
        active:      SysaruApp::PushLicense.activated?,
        provisioned: SysaruApp::PushLicense.provisioned?,
        status:      SysaruApp::PushLicense.status.except("relay_url"),
      }
    end

    # Pull the allowance snapshot on demand rather than waiting for the hourly
    # job, for an admin who just cleared a backlog and wants the current number.
    def refresh_quota
      quota = SysaruApp::PushLicense.refresh_quota
      render json: { quota: quota }
    end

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
  end
end
