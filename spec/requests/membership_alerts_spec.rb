# frozen_string_literal: true

require "rails_helper"

describe "Payment alerts switch" do
  fab!(:admin)
  fab!(:member, :user)

  before { SiteSetting.sysaru_app_enabled = true }

  def with_pay(enabled = true)
    RSpec::Mocks::ConstantMutator.stub("SysaruPay", Module.new)
    without_partial_double_verification do
      allow(SiteSetting).to receive(:sysaru_pay_enabled).and_return(enabled)
    end
  end

  def license(active = true)
    SiteSetting.sysaru_app_push_relay_mode = "provisioned"
    PluginStore.set("sysaru_app", "push_status", { "active" => active })
  end

  def read_admin
    get "/admin/plugins/sysaru-app/features/flags.json"
    expect(response.status).to eq(200)
    response.parsed_body
  end

  def save(values)
    put "/admin/plugins/sysaru-app/features/flags.json", params: values
  end

  it "is on by default and keeps what an admin saves" do
    sign_in(admin)
    expect(read_admin["membership_alerts"]).to eq(true)

    save(membership_alerts: false)
    expect(response.status).to eq(200)
    expect(SiteSetting.sysaru_app_membership_alerts).to eq(false)
    expect(read_admin["membership_alerts"]).to eq(false)

    save(membership_alerts: true)
    expect(read_admin["membership_alerts"]).to eq(true)
  end

  it "is left alone by a save without its key, and leaves the other two alone" do
    sign_in(admin)
    save(membership_alerts: false)
    save(members_notice: true)
    expect(SiteSetting.sysaru_app_membership_alerts).to eq(false)

    save(membership_alerts: true)
    expect(SiteSetting.sysaru_app_members_notice).to eq(true)
    expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(true)
  end

  it "says whether push is on and licensed, and asks nobody over the network" do
    with_pay
    any_request = stub_request(:any, /.*/)
    sign_in(admin)
    expect(read_admin["push_license"]).to eq(false)

    license
    expect(read_admin["push_license"]).to eq(false)

    SiteSetting.sysaru_app_push_notifications_enabled = true
    expect(read_admin).to include("push_license" => true, "pay_on" => true)

    license(false)
    expect(read_admin["push_license"]).to eq(false)
    expect(any_request).not_to have_been_requested
  end

  it "counts a forum's own relay as licensed once its address is saved" do
    SiteSetting.sysaru_app_push_notifications_enabled = true
    SiteSetting.sysaru_app_push_relay_mode = "custom"
    sign_in(admin)
    expect(read_admin["push_license"]).to eq(false)

    SiteSetting.sysaru_app_push_relay_custom_url = "https://relay.example.com"
    expect(read_admin["push_license"]).to eq(true)
  end

  it "answers only an admin" do
    sign_in(member)
    get "/admin/plugins/sysaru-app/features/flags.json"
    expect(response.status).to eq(404)

    save(membership_alerts: false)
    expect(response.status).to eq(404)
    expect(SiteSetting.sysaru_app_membership_alerts).to eq(true)
  end
end
