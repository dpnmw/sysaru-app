# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::PushDirectChat do
  fab!(:recipient, :user)
  fab!(:sender, :user)

  before do
    SiteSetting.chat_enabled = true
    SiteSetting.sysaru_app_push_notifications_enabled = true
    SysaruApp::PushSubscription.create!(
      user_id: recipient.id,
      device_token: "device-token-for-spec",
      platform: "ios",
      application_name: "sysaru",
    )
  end

  def payload(channel_id:, message_id:, direct: true)
    {
      notification_type: Notification.types[:chat_message],
      chat_message_id: message_id,
      channel_id: channel_id,
      is_direct_message_channel: direct,
      username: sender.username,
      excerpt: "The secret chat text",
    }
  end

  def pushed
    Jobs::SysaruSendPushNotification.jobs.map { |job| job["args"].first.deep_symbolize_keys }
  end

  describe ".deliver" do
    it "sends neutral words and the chat ids for a direct message" do
      described_class.deliver(recipient, payload(channel_id: 41, message_id: 4321))

      expect(pushed).to eq(
        [
          {
            user_id: recipient.id,
            title: "New Chat Message",
            body: "",
            data: {
              notification_type: Notification.types[:chat_message].to_s,
              base_url: Discourse.base_url,
              is_chat: true,
              chat_channel_id: 41,
              chat_message_id: 4321,
            },
          },
        ],
      )
    end

    it "sends nothing for a category channel" do
      described_class.deliver(recipient, payload(channel_id: 41, message_id: 4321, direct: false))

      expect(pushed).to be_empty
    end

    it "sends nothing for a mention payload" do
      mention = payload(channel_id: 41, message_id: 4321).merge(notification_type: Notification.types[:chat_mention])
      described_class.deliver(recipient, mention)

      expect(pushed).to be_empty
    end

    it "sends one push when the same message is announced twice" do
      2.times { described_class.deliver(recipient, payload(channel_id: 41, message_id: 4321)) }

      expect(pushed.size).to eq(1)
    end

    it "sends nothing to a person with no app registered" do
      SysaruApp::PushSubscription.where(user_id: recipient.id).delete_all
      described_class.deliver(recipient, payload(channel_id: 41, message_id: 4321))

      expect(pushed).to be_empty
    end

    it "sends nothing when push is off in the plugin" do
      SiteSetting.sysaru_app_push_notifications_enabled = false
      described_class.deliver(recipient, payload(channel_id: 41, message_id: 4321))

      expect(pushed).to be_empty
    end
  end

  describe ".first_for?" do
    def chat_notification(type, message_id)
      Fabricate(
        :notification,
        user: recipient,
        notification_type: Notification.types[type],
        topic: nil,
        post_number: nil,
        data: { chat_message_id: message_id, chat_channel_id: 41 }.to_json,
      )
    end

    it "lets a message through once for a person" do
      notification = chat_notification(:chat_watched_thread, 900)

      expect(described_class.first_for?(recipient.id, notification)).to eq(true)
      expect(described_class.first_for?(recipient.id, notification)).to eq(false)
    end

    it "does not hold back a type that carries no chat message" do
      notification = chat_notification(:chat_invitation, 900)
      2.times { expect(described_class.first_for?(recipient.id, notification)).to eq(true) }
    end

    it "does not push a direct message again after a watched thread notification" do
      notification = chat_notification(:chat_watched_thread, 901)
      described_class.first_for?(recipient.id, notification)
      described_class.deliver(recipient, payload(channel_id: 41, message_id: 901))

      expect(pushed).to be_empty
    end
  end
end
