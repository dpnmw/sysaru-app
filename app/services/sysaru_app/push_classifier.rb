# frozen_string_literal: true

module SysaruApp
  class PushClassifier
    CHAT_TYPES = %i[chat_mention chat_message chat_invitation chat_watched_thread].freeze

    def self.private_push(notification)
      type  = notification.notification_type
      topic = notification.topic
      types = Notification.types

      if type == types[:private_message] ||
         type == types[:invited_to_private_message] ||
         topic&.private_message?
        title =
          if topic&.topic_allowed_groups&.exists?
            "New Group Message"
          else
            "New Private Message"
          end
        return(
          generic(
            title,
            type,
            topic_id: topic&.id,
            post_number: notification.post_number,
            is_pm: true,
          )
        )
      end

      if CHAT_TYPES.any? { |name| types[name] == type }
        channel_id = notification.data_hash[:chat_channel_id]
        return nil if chat_public?(channel_id)
        return(
          generic(
            "New Chat Message",
            type,
            post_number: notification.post_number,
            is_chat: true,
            chat_channel_id: channel_id,
            chat_message_id: notification.data_hash[:chat_message_id],
            chat_thread_id: notification.data_hash[:chat_thread_id],
          )
        )
      end

      post = post_for(notification)
      if post && !Guardian.new.can_see?(post)
        return(
          generic("Private Reply", type, topic_id: topic&.id, post_number: notification.post_number)
        )
      end

      if post.nil? && topic && !Guardian.new.can_see?(topic)
        return(
          generic(
            "New Notification",
            type,
            topic_id: topic.id,
            post_number: notification.post_number,
          )
        )
      end

      nil
    end

    def self.generic(title, type, **routing)
      {
        title: title,
        data: { notification_type: type.to_s, base_url: Discourse.base_url }.merge(routing).compact,
      }
    end

    def self.post_for(notification)
      notification.post
    rescue StandardError
      nil
    end

    def self.chat_public?(channel_id)
      return false unless defined?(::Chat::Channel) && channel_id

      channel = ::Chat::Channel.find_by(id: channel_id)
      return false unless channel

      guardian = Guardian.new
      guardian.respond_to?(:can_preview_chat_channel?) &&
        guardian.can_preview_chat_channel?(channel)
    rescue StandardError
      false
    end
  end
end
