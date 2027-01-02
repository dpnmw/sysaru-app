# frozen_string_literal: true

require "rails_helper"

describe "Membership in profiles" do
  fab!(:admin)
  fab!(:member, :user)

  before { SiteSetting.sysaru_app_enabled = true }

  def install_pay
    RSpec::Mocks::ConstantMutator.stub("SysaruPay", Module.new)
  end

  def pay_switch(value)
    without_partial_double_verification do
      allow(SiteSetting).to receive(:sysaru_pay_enabled).and_return(value)
    end
  end

  def with_pay(enabled = true)
    install_pay
    pay_switch(enabled)
  end

  def config
    get "/sysaru-app/config.json"
    expect(response.status).to eq(200)
    response.parsed_body
  end

  def served
    config["membership_profiles"]
  end

  def version
    PluginStore.get("sysaru_app", "config_version:sysaru") || 0
  end

  def read_admin
    get "/admin/plugins/sysaru-app/features/flags.json"
  end

  def save(values)
    put "/admin/plugins/sysaru-app/features/flags.json", params: values
  end

  describe "the config the app reads" do
    it "is on by default once Pay is on" do
      expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(true)

      with_pay
      expect(served).to eq(true)
    end

    it "is false without Pay" do
      expect(served).to eq(false)
    end

    it "is false when the Pay module is there without its switch" do
      install_pay

      expect(served).to eq(false)
    end

    it "is false when the switch is there without the Pay module" do
      pay_switch(true)

      expect(served).to eq(false)
    end

    it "is false while Pay is turned off" do
      with_pay(false)

      expect(served).to eq(false)
    end

    it "is false when the Pay switch answers with anything but true" do
      with_pay(nil)

      expect(served).to eq(false)
    end

    it "is false while the setting is off" do
      with_pay
      SiteSetting.sysaru_app_membership_in_profiles = false

      expect(served).to eq(false)
    end

    it "is false when reading the Pay switch raises" do
      install_pay
      without_partial_double_verification do
        allow(SiteSetting).to receive(:sysaru_pay_enabled).and_raise(StandardError, "broken")
      end

      expect(served).to eq(false)
    end

    it "is false when reading its own setting raises" do
      with_pay
      allow(SiteSetting).to receive(:sysaru_app_membership_in_profiles).and_raise(
        StandardError,
        "broken",
      )

      expect(served).to eq(false)
    end

    it "gives a signed in member the same answer" do
      with_pay
      sign_in(member)

      expect(served).to eq(true)
    end
  end

  describe "the etag" do
    def revalidate(etag)
      get "/sysaru-app/config.json", headers: { "If-None-Match" => etag }
    end

    it "sends the new value, not a 304, when Pay is turned on" do
      with_pay(false)
      expect(served).to eq(false)
      old = response.headers["ETag"]
      before_version = version

      pay_switch(true)
      revalidate(old)

      expect(version).to eq(before_version)
      expect(response.status).to eq(200)
      expect(response.parsed_body["membership_profiles"]).to eq(true)
    end

    it "sends the new value, not a 304, when Pay is turned off" do
      with_pay
      expect(served).to eq(true)
      old = response.headers["ETag"]

      pay_switch(false)
      revalidate(old)

      expect(response.status).to eq(200)
      expect(response.parsed_body["membership_profiles"]).to eq(false)
    end

    it "sends the new value, not a 304, when the Pay plugin is removed" do
      get "/sysaru-app/config.json"
      without_pay = response.headers["ETag"]

      with_pay
      revalidate(without_pay)
      with = response.headers["ETag"]

      expect(response.status).to eq(200)
      expect(with).not_to eq(without_pay)
    end

    it "answers 304 while nothing changed" do
      with_pay
      served
      revalidate(response.headers["ETag"])

      expect(response.status).to eq(304)
    end
  end

  describe "the admin card" do
    context "as an admin" do
      before { sign_in(admin) }

      it "reads the setting and that Pay is not found" do
        read_admin

        expect(response.status).to eq(200)
        expect(response.parsed_body["membership_in_profiles"]).to eq(true)
        expect(response.parsed_body["pay_on"]).to eq(false)
      end

      it "reads that Pay is on" do
        with_pay
        read_admin

        expect(response.parsed_body["pay_on"]).to eq(true)
      end

      it "reads that Pay is turned off" do
        with_pay(false)
        read_admin

        expect(response.parsed_body["pay_on"]).to eq(false)
      end

      it "saves the switch off and on again and moves the config version" do
        with_pay
        before_version = version

        save(membership_in_profiles: false)

        expect(response.status).to eq(200)
        expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(false)
        expect(version).to eq(before_version + 1)
        expect(served).to eq(false)

        save(membership_in_profiles: true)

        expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(true)
        expect(served).to eq(true)
      end

      it "leaves the setting alone when a request does not carry it" do
        SiteSetting.sysaru_app_membership_in_profiles = false

        save(watch_list_sync_enabled: true)
        save(video_role_for_posts: false)
        save(home_slider: { style: "card" })
        save(related_topics: { style: "full" })

        expect(response.status).to eq(200)
        expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(false)
      end

      it "changes no other card's settings when it saves" do
        SiteSetting.sysaru_app_watch_list_sync_enabled = true
        SiteSetting.sysaru_app_video_thumbnails_enabled = false
        SiteSetting.sysaru_app_video_role_for_posts = false
        SiteSetting.sysaru_app_video_role_for_messages = true
        SiteSetting.sysaru_app_video_min_role = "tl2"
        SiteSetting.sysaru_app_home_slider_style = "card"
        SiteSetting.sysaru_app_related_topics_style = "full"

        save(membership_in_profiles: false)

        expect(SiteSetting.sysaru_app_watch_list_sync_enabled).to eq(true)
        expect(SiteSetting.sysaru_app_video_thumbnails_enabled).to eq(false)
        expect(SiteSetting.sysaru_app_video_role_for_posts).to eq(false)
        expect(SiteSetting.sysaru_app_video_role_for_messages).to eq(true)
        expect(SiteSetting.sysaru_app_video_min_role).to eq("tl2")
        expect(SiteSetting.sysaru_app_home_slider_style).to eq("card")
        expect(SiteSetting.sysaru_app_related_topics_style).to eq("full")
      end
    end

    it "is refused to a member" do
      sign_in(member)

      read_admin
      expect(response.status).to eq(404)

      save(membership_in_profiles: false)
      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(true)
    end

    it "is refused to a visitor" do
      read_admin
      expect(response.status).to eq(404)

      save(membership_in_profiles: false)
      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(true)
    end
  end
end
