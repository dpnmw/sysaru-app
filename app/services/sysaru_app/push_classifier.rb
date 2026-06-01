# frozen_string_literal: true

module SysaruApp
  # Privacy gate for push payloads.
  #
  # Returns a generic { title:, data: } descriptor for any notification whose
  # content is NOT publicly visible — private messages, group messages,
  # replies/mentions in restricted categories, and private chat. The generic
  # payload carries NO username, NO message body, NO topic title, and NO
  # slug-bearing URL: only a generic title plus a bare numeric id for routing.
  #
  # Returns nil for public content, in which case the caller builds the full
  # title + body + deeplink payload exactly as before.
  class PushClassifier
    def self.private_push(notification)
      type  = notification.notification_type
      topic = notification.topic
      types = Notification.types

      # --- Private / group messages: generic only, never content. ---
      if type == types[:private_message] ||
         type == types[:invited_to_private_message] ||
         topic&.private_message?
        title =
          if topic&.topic_allowed_groups&.exists?
            "New Group Message"
          else
            "New Private Message"
          end
        return generic(title, type, topic_id: topic&.id, is_pm: true)
      end

      # --- Chat: generic unless the channel is publicly visible. ---
      if [types[:chat_mention], types[:chat_message]].include?(type)
        channel_id = notification.data_hash[:chat_channel_id]
        return nil if chat_public?(channel_id) # public chat -> full payload
        return generic("New Chat Message", type, chat_channel_id: channel_id)
      end

      # --- Post-based: anything not anonymously visible is private. ---
      post = post_for(notification)
      if post && !Guardian.new.can_see?(post)
        return generic("Private Reply", type, topic_id: topic&.id)
      end

      nil # public — caller builds the full payload
    end

    # NO username, body, topic title, or post_url. Generic title + routing id.
    def self.generic(title, type, **routing)
      { title: title, data: { notification_type: type.to_s }.merge(routing).compact }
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
