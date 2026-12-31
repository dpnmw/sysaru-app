# frozen_string_literal: true

require "rails_helper"

describe "Phone alerts while notifications are paused" do
  fab!(:recipient, :user)
  fab!(:post)

  before { SiteSetting.sysaru_app_push_notifications_enabled = true }

  def notify
    Fabricate(
      :notification,
      user: recipient,
      notification_type: Notification.types[:replied],
      topic: post.topic,
      post_number: post.post_number,
      data: { display_username: post.user.username }.to_json,
    )
  end

  def pushed
    Jobs::SysaruSendPushNotification.jobs.map { |job| job["args"].first["user_id"] }
  end

  it "sends an alert when nothing is paused" do
    notify

    expect(pushed).to eq([recipient.id])
  end

  it "sends nothing during a pause and keeps the notification" do
    UserNotificationPause.new(user: recipient).start(ends_at: 1.hour.from_now)

    expect { notify }.to change { recipient.notifications.count }.by(1)
    expect(pushed).to be_empty
  end

  it "sends again once the pause has ended" do
    freeze_time
    UserNotificationPause.new(user: recipient).start(ends_at: 1.hour.from_now)
    freeze_time 2.hours.from_now
    notify

    expect(pushed).to eq([recipient.id])
  end
end
