# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::PushClassifier do
  fab!(:recipient, :user)
  fab!(:sender, :user)

  def notification_for(type, **attributes)
    Fabricate(
      :notification,
      user: recipient,
      notification_type: Notification.types[type],
      **attributes,
    )
  end

  describe ".private_push" do
    it "sends routing fields and no text for a private message" do
      topic =
        Fabricate(
          :private_message_topic,
          user: sender,
          recipient: recipient,
          title: "Secret plans for the quarter",
        )
      Fabricate(:post, topic: topic, user: sender)
      post = Fabricate(:post, topic: topic, user: sender, raw: "The secret message body")
      notification =
        notification_for(
          :private_message,
          post: post,
          data: { topic_title: topic.title, display_username: sender.username }.to_json,
        )

      expect(described_class.private_push(notification)).to eq(
        title: "New Private Message",
        data: {
          notification_type: Notification.types[:private_message].to_s,
          base_url: Discourse.base_url,
          topic_id: topic.id,
          post_number: post.post_number,
          is_pm: true,
        },
      )
    end

    context "with chat" do
      before { SiteSetting.chat_enabled = true }

      fab!(:channel) { Fabricate(:direct_message_channel, users: [sender, recipient]) }

      def chat_notification(extra = {})
        notification_for(
          :chat_mention,
          topic: nil,
          post_number: nil,
          data: {
            chat_channel_id: channel.id,
            chat_message_id: 4321,
            mentioned_by_username: sender.username,
            chat_channel_title: "Secret channel title",
            message_excerpt: "The secret chat text",
          }.merge(extra).to_json,
        )
      end

      it "sends routing fields and no text for a private chat message" do
        expect(described_class.private_push(chat_notification)).to eq(
          title: "New Chat Message",
          data: {
            notification_type: Notification.types[:chat_mention].to_s,
            base_url: Discourse.base_url,
            is_chat: true,
            chat_channel_id: channel.id,
            chat_message_id: 4321,
          },
        )
      end

      it "adds the thread id for a message in a thread" do
        expect(described_class.private_push(chat_notification(chat_thread_id: 87))).to eq(
          title: "New Chat Message",
          data: {
            notification_type: Notification.types[:chat_mention].to_s,
            base_url: Discourse.base_url,
            is_chat: true,
            chat_channel_id: channel.id,
            chat_message_id: 4321,
            chat_thread_id: 87,
          },
        )
      end

      it "sends the neutral words for an invitation to a private channel" do
        notification =
          notification_for(
            :chat_invitation,
            topic: nil,
            post_number: nil,
            data: {
              chat_channel_id: channel.id,
              chat_channel_title: "Secret channel title",
              invited_by_username: sender.username,
            }.to_json,
          )

        expect(described_class.private_push(notification)).to eq(
          title: "New Chat Message",
          data: {
            notification_type: Notification.types[:chat_invitation].to_s,
            base_url: Discourse.base_url,
            is_chat: true,
            chat_channel_id: channel.id,
          },
        )
      end

      it "sends the neutral words for a watched thread in a private channel" do
        notification =
          notification_for(
            :chat_watched_thread,
            topic: nil,
            post_number: nil,
            data: {
              chat_channel_id: channel.id,
              chat_message_id: 4321,
              chat_thread_id: 87,
              username: sender.username,
              description: "The secret thread text",
            }.to_json,
          )

        expect(described_class.private_push(notification)).to eq(
          title: "New Chat Message",
          data: {
            notification_type: Notification.types[:chat_watched_thread].to_s,
            base_url: Discourse.base_url,
            is_chat: true,
            chat_channel_id: channel.id,
            chat_message_id: 4321,
            chat_thread_id: 87,
          },
        )
      end

      it "leaves an invitation to a public channel to the regular push" do
        public_channel = Fabricate(:category_channel)
        notification =
          notification_for(
            :chat_invitation,
            topic: nil,
            post_number: nil,
            data: { chat_channel_id: public_channel.id, chat_channel_title: "Open" }.to_json,
          )

        expect(described_class.private_push(notification)).to be_nil
      end
    end

    it "sends routing fields and no text for a reply in a restricted category" do
      category = Fabricate(:private_category, group: Fabricate(:group))
      topic = Fabricate(:topic, category: category, title: "Secret members only topic")
      Fabricate(:post, topic: topic)
      post = Fabricate(:post, topic: topic, user: sender, raw: "The secret reply body")
      notification =
        notification_for(
          :replied,
          post: post,
          data: { topic_title: topic.title, display_username: sender.username }.to_json,
        )

      expect(described_class.private_push(notification)).to eq(
        title: "Private Reply",
        data: {
          notification_type: Notification.types[:replied].to_s,
          base_url: Discourse.base_url,
          topic_id: topic.id,
          post_number: post.post_number,
        },
      )
    end

    it "leaves a public reply to the regular push" do
      topic = Fabricate(:topic)
      Fabricate(:post, topic: topic)
      post = Fabricate(:post, topic: topic, user: sender)

      expect(described_class.private_push(notification_for(:replied, post: post))).to be_nil
    end

    it "sends neutral words for a notification about a restricted topic that names no post" do
      category = Fabricate(:private_category, group: Fabricate(:group))
      topic = Fabricate(:topic, category: category, title: "Secret members only topic")
      notification =
        notification_for(
          :votes_released,
          topic: topic,
          post_number: nil,
          data: { message: "votes_released", title: "votes_released" }.to_json,
        )

      expect(described_class.private_push(notification)).to eq(
        title: "New Notification",
        data: {
          notification_type: Notification.types[:votes_released].to_s,
          base_url: Discourse.base_url,
          topic_id: topic.id,
        },
      )
    end

    it "leaves a public topic notification that names no post to the regular push" do
      topic = Fabricate(:topic)
      notification = notification_for(:votes_released, topic: topic, post_number: nil)

      expect(described_class.private_push(notification)).to be_nil
    end
  end
end
