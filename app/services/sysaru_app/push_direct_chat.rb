# frozen_string_literal: true

module SysaruApp
  class PushDirectChat
    TITLE = "New Chat Message"
    CLAIM_TTL = 10.minutes.to_i
    CLAIMED_TYPES = %i[chat_mention chat_message chat_watched_thread].freeze

    def self.deliver(user, payload)
      return unless SiteSetting.sysaru_app_push_notifications_enabled
      return unless user && payload.respond_to?(:[])
      return unless payload[:notification_type] == Notification.types[:chat_message]
      return unless payload[:is_direct_message_channel]

      message_id = payload[:chat_message_id]
      channel_id = payload[:channel_id]
      return if message_id.blank? || channel_id.blank?
      return unless SysaruApp::PushSubscription.where(user_id: user.id).exists?
      return unless DiscoursePluginRegistry.push_notification_filters.all? { |f| f.call(user, payload) }
      return unless claim(user.id, message_id)

      Jobs.enqueue(
        :sysaru_send_push_notification,
        user_id: user.id,
        title: TITLE,
        body: "",
        data: {
          notification_type: payload[:notification_type].to_s,
          base_url: Discourse.base_url,
          is_chat: true,
          chat_channel_id: channel_id,
          chat_message_id: message_id,
          chat_thread_id: thread_id_for(message_id),
        }.compact,
      )
    rescue StandardError => e
      Rails.logger.warn("[SysaruApp::PushDirectChat] #{e.class}: #{e.message}")
      nil
    end

    def self.first_for?(user_id, notification)
      return true unless claimed_type?(notification.notification_type)

      message_id = notification.data_hash[:chat_message_id]
      return true if message_id.blank?

      claim(user_id, message_id)
    end

    def self.claim(user_id, message_id)
      Discourse.redis.set("sysaru_app:chat_push:#{user_id}:#{message_id}", "1", nx: true, ex: CLAIM_TTL) ? true : false
    end

    def self.claimed_type?(type)
      CLAIMED_TYPES.any? { |name| Notification.types[name] == type }
    end

    def self.thread_id_for(message_id)
      return nil unless defined?(::Chat::Message)

      ::Chat::Message.where(id: message_id).pick(:thread_id)
    rescue StandardError
      nil
    end
  end
end
