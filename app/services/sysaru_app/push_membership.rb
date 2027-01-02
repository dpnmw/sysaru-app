# frozen_string_literal: true

module SysaruApp
  class PushMembership
    def self.deliver(user, kind, details = nil)
      return unless enabled? && reachable?(user)

      title = title_for(user, kind, details)
      return if title.blank?

      Jobs.enqueue(
        :sysaru_send_push_notification,
        user_id: user.id,
        title: title,
        body: "",
        data: {
          notification_type: Notification.types[:custom].to_s,
          base_url: Discourse.base_url,
          is_membership: true,
        },
      )
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp::PushMembership] #{e.class}: #{e.message}")
      nil
    end

    def self.enabled?
      SiteSetting.sysaru_app_membership_alerts == true && ConfigBuilder.pay_ready? && push_ready?
    end

    def self.push_ready?
      SiteSetting.sysaru_app_push_notifications_enabled == true && PushLicense.delivery_ready?
    end

    def self.reachable?(user)
      return false unless user
      return false if !user.active? || user.staged? || user.suspended? || user.do_not_disturb?

      PushSubscription.where(user_id: user.id).exists?
    end

    def self.title_for(user, kind, details)
      I18n.with_locale(user.effective_locale) do
        case kind
        when :grace
          I18n.t("sysaru_app.push.membership_failed")
        when :ending
          ends_at = (details || {})[:access_until]
          next if ends_at.blank?

          zone = ActiveSupport::TimeZone[user.user_option&.timezone.to_s] || Time.zone
          date =
            I18n.l(
              ends_at.in_time_zone(zone).to_date,
              format: I18n.t("sysaru_app.push.membership_date"),
            )
          I18n.t("sysaru_app.push.membership_ending", date: date)
        end
      end
    end

    private_class_method :enabled?, :reachable?, :title_for
  end
end
