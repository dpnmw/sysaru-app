# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::PushMembership do
  fab!(:member, :user)

  let(:relay) { "https://relay.example.com/send" }
  let(:ends_at) { Time.zone.parse("2027-01-21 12:00:00 UTC") }
  let(:details) do
    {
      entitlement_id: 7,
      plan_name: "Secret Plan",
      plan_kind: "membership",
      access_until: ends_at,
      environment: "production",
    }
  end

  before do
    freeze_time Time.zone.parse("2027-01-19 09:00:00 UTC")
    SiteSetting.sysaru_app_enabled = true
    SiteSetting.sysaru_app_push_notifications_enabled = true
    SiteSetting.sysaru_app_push_relay_mode = "custom"
    SiteSetting.sysaru_app_push_relay_custom_url = "https://relay.example.com"
    SiteSetting.sysaru_app_push_relay_token = "spec-token"
    with_pay
    device(member)
  end

  def with_pay(enabled = true)
    RSpec::Mocks::ConstantMutator.stub("SysaruPay", Module.new)
    without_partial_double_verification do
      allow(SiteSetting).to receive(:sysaru_pay_enabled).and_return(enabled)
    end
  end

  def device(user, token = "device-token-for-spec")
    SysaruApp::PushSubscription.create!(
      user_id: user.id,
      device_token: token,
      platform: "ios",
      application_name: "sysaru",
    )
  end

  def grace(user = member, data = details)
    DiscourseEvent.trigger(:sysaru_pay_membership_grace, user, data)
  end

  def ending(user = member, data = details)
    DiscourseEvent.trigger(:sysaru_pay_membership_ending, user, data)
  end

  def pushed
    Jobs::SysaruSendPushNotification.jobs.map { |job| job["args"].first.deep_symbolize_keys }
  end

  def titles
    pushed.map { |job| job[:title] }
  end

  def expect_silence
    grace
    ending
    expect(pushed).to be_empty
  end

  it "queues one alert for each event, with nothing private in it" do
    grace
    ending

    data = {
      notification_type: Notification.types[:custom].to_s,
      base_url: Discourse.base_url,
      is_membership: true,
    }
    expect(pushed.map { |job| job.slice(:user_id, :title, :body, :data) }).to eq(
      [
        {
          user_id: member.id,
          title: "Your membership status failed to update",
          body: "",
          data: data,
        },
        {
          user_id: member.id,
          title: "Your membership ends on January 21, 2027",
          body: "",
          data: data,
        },
      ],
    )
    expect(pushed.to_json).not_to include("Secret Plan")
  end

  it "reaches the relay once for each device and logs nothing" do
    device(member, "second-device-token")
    sent = stub_request(:post, relay).to_return(status: 201)
    Jobs.run_immediately!
    logger = track_log_messages { grace }

    expect(sent).to have_been_requested.twice
    expect(
      a_request(:post, relay).with do |request|
        JSON.parse(request.body)["title"] == "Your membership status failed to update"
      end,
    ).to have_been_made.twice
    expect(logger.warnings + logger.errors).to be_empty
  end

  it "counts the alert with the other private alerts" do
    stub_request(:post, relay).to_return(status: 201)
    Jobs.run_immediately!
    grace

    expect(SysaruApp::DailyStat.sum_since("push_sent.other", Date.current)).to eq(1)
  end

  describe "with something off" do
    it "sends nothing while the switch is off" do
      SiteSetting.sysaru_app_membership_alerts = false
      expect_silence
    end

    it "sends nothing while Pay is off" do
      with_pay(false)
      expect_silence
    end

    it "sends nothing while push is off" do
      SiteSetting.sysaru_app_push_notifications_enabled = false
      expect_silence
    end

    it "sends nothing without a push license" do
      SiteSetting.sysaru_app_push_relay_mode = "provisioned"
      expect_silence
    end

    it "sends with an active push license" do
      SiteSetting.sysaru_app_push_relay_mode = "provisioned"
      PluginStore.set("sysaru_app", "push_status", { "active" => true })
      grace
      expect(pushed.size).to eq(1)
    end

    it "sends nothing while the plugin is off" do
      SiteSetting.sysaru_app_enabled = false
      expect_silence
    end
  end

  it "sends nothing when Pay is not installed" do
    RSpec::Mocks.space.proxy_for(SiteSetting).reset
    hide_const("SysaruPay")
    expect_silence
  end

  describe "a member who should not be alerted" do
    it "sends nothing to a member with no device" do
      SysaruApp::PushSubscription.where(user_id: member.id).delete_all
      expect_silence
    end

    it "drops the alert while notifications are paused" do
      UserNotificationPause.new(user: member).start(ends_at: 1.hour.from_now)
      expect_silence

      freeze_time 2.hours.from_now
      expect(pushed).to be_empty
      grace
      expect(pushed.size).to eq(1)
    end

    it "sends nothing to a suspended member" do
      member.update!(suspended_at: 1.day.ago, suspended_till: 1.year.from_now)
      expect_silence
    end

    it "sends nothing to a staged account" do
      member.update!(staged: true)
      expect_silence
    end

    it "sends nothing to an inactive account" do
      member.update!(active: false)
      expect_silence
    end

    it "sends nothing without a member" do
      grace(nil)
      ending(nil)
      expect(pushed).to be_empty
    end
  end

  describe "the words" do
    it "speaks the member's language" do
      member.update!(locale: "de")
      grace
      ending

      expect(titles).to eq(
        [
          "Der Status deiner Mitgliedschaft konnte nicht aktualisiert werden",
          "Deine Mitgliedschaft endet am 21. Januar 2027",
        ],
      )
    end

    it "speaks the forum's language to a member who chose none" do
      SiteSetting.default_locale = "ja"
      ending

      expect(titles).to eq(["メンバーシップは2027年1月21日に終了します"])
    end

    it "gives the date in the member's time zone" do
      late = details.merge(access_until: Time.zone.parse("2027-01-21 23:30:00 UTC"))
      member.user_option.update!(timezone: "Asia/Tokyo")
      ending(member, late)
      member.user_option.update!(timezone: "America/Los_Angeles")
      ending(member.reload, late)
      early = details.merge(access_until: Time.zone.parse("2027-01-21 00:30:00 UTC"))
      ending(member, early)

      expect(titles).to eq(
        [
          "Your membership ends on January 22, 2027",
          "Your membership ends on January 21, 2027",
          "Your membership ends on January 20, 2027",
        ],
      )
    end

    it "uses UTC when the member has no time zone or an unknown one" do
      member.user_option.update!(timezone: nil)
      ending
      member.user_option.update_columns(timezone: "Nowhere/Town")
      ending(member.reload)

      expect(titles.uniq).to eq(["Your membership ends on January 21, 2027"])
      expect(titles.size).to eq(2)
    end

    it "has words and a readable date in every language" do
      locales = LocaleSiteSetting.supported_locales
      member.user_option.update!(timezone: "UTC")
      locales.each do |locale|
        member.update_columns(locale: locale)
        grace
        ending
      end

      expect(titles.size).to eq(locales.size * 2)
      expect(titles.grep(/%|translation missing|[\[\]{}]|[—–]/i)).to be_empty
      expect(titles.each_slice(2).map(&:last)).to all(match(/2027/).and(match(/21/)))
      expect(titles.each_slice(2).map(&:first).uniq.size).to be > 40
    end
  end

  describe "a payload with something missing" do
    it "still says the status failed to update" do
      grace(member, {})
      grace(member, nil)

      expect(titles).to eq(["Your membership status failed to update"] * 2)
    end

    it "sends no ending alert without a date" do
      ending(member, details.except(:access_until))
      ending(member, details.merge(access_until: nil))
      ending(member, nil)

      expect(pushed).to be_empty
    end

    it "needs no other key" do
      ending(member, { access_until: ends_at })

      expect(titles).to eq(["Your membership ends on January 21, 2027"])
    end

    it "logs a date it cannot read and never raises" do
      logger = track_log_messages { ending(member, { access_until: "not a date" }) }

      expect(pushed).to be_empty
      expect(logger.warnings.size).to eq(1)
    end
  end
end
