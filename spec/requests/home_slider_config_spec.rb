# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::ConfigController do
  fab!(:group)
  fab!(:member, :user)
  fab!(:outsider, :user)
  fab!(:admin)
  fab!(:open_category) { Fabricate(:category, name: "Open Announcements") }
  fab!(:secret_category) { Fabricate(:private_category, group: group, name: "Hidden Staff Lounge") }

  before do
    SiteSetting.sysaru_app_enabled = true
    group.add(member)
  end

  def choose(category, **settings)
    SiteSetting.sysaru_app_home_slider_enabled = true
    SiteSetting.sysaru_app_home_slider_category = category&.id.to_s
    settings.each { |key, value| SiteSetting.public_send(:"sysaru_app_home_slider_#{key}=", value) }
  end

  def slider
    response.parsed_body["home_slider"]
  end

  it "serves no slider while the setting is off, with the key present" do
    SiteSetting.sysaru_app_home_slider_category = open_category.id.to_s

    get "/sysaru-app/config.json"

    expect(response.status).to eq(200)
    expect(response.parsed_body).to have_key("home_slider")
    expect(slider).to be_nil
  end

  it "serves the slider to a signed out reader when the category is public" do
    choose(open_category, style: "card", count: 7)

    get "/sysaru-app/config.json"

    expect(slider).to eq(
      "style" => "card",
      "category_id" => open_category.id,
      "title" => "Open Announcements",
      "count" => 7,
    )
  end

  it "uses the title the forum typed" do
    choose(open_category, title: "Featured")

    get "/sysaru-app/config.json"

    expect(slider["title"]).to eq("Featured")
  end

  it "serves the full picture style, five topics, by default" do
    choose(open_category)

    get "/sysaru-app/config.json"

    expect(slider["style"]).to eq("full")
    expect(slider["count"]).to eq(5)
  end

  it "serves nothing to a signed out reader when the category is private" do
    choose(secret_category, title: "")

    get "/sysaru-app/config.json"

    expect(slider).to be_nil
    expect(response.body).not_to include("Hidden Staff Lounge")
    expect(response.body).not_to include("category_id")
  end

  it "serves nothing to a member without access to the category" do
    choose(secret_category)
    sign_in(outsider)

    get "/sysaru-app/config.json"

    expect(slider).to be_nil
    expect(response.body).not_to include("Hidden Staff Lounge")
    expect(response.body).not_to include("category_id")
  end

  it "serves the slider to a member with access to the category" do
    choose(secret_category)
    sign_in(member)

    get "/sysaru-app/config.json"

    expect(slider["category_id"]).to eq(secret_category.id)
    expect(slider["title"]).to eq("Hidden Staff Lounge")
  end

  it "serves the slider to an admin" do
    choose(secret_category)
    sign_in(admin)

    get "/sysaru-app/config.json"

    expect(slider["category_id"]).to eq(secret_category.id)
  end

  it "serves nothing when no category is chosen" do
    choose(nil)

    get "/sysaru-app/config.json"

    expect(slider).to be_nil
  end

  it "serves nothing when the chosen category was deleted" do
    choose(open_category)
    open_category.destroy!

    get "/sysaru-app/config.json"

    expect(slider).to be_nil
    expect(response.body).not_to include("Open Announcements")
  end

  it "never lets one reader's answer stand in for another's through the etag" do
    choose(secret_category)

    sign_in(member)
    get "/sysaru-app/config.json"
    member_etag = response.headers["ETag"]
    expect(slider).to be_present

    sign_out
    get "/sysaru-app/config.json", headers: { "If-None-Match" => member_etag }

    expect(response.status).to eq(200)
    expect(slider).to be_nil
  end

  it "answers 304 to the same reader whose answer has not changed" do
    choose(open_category)

    get "/sysaru-app/config.json"
    etag = response.headers["ETag"]
    get "/sysaru-app/config.json", headers: { "If-None-Match" => etag }

    expect(response.status).to eq(304)
  end

  it "changes the etag when the category is renamed" do
    choose(open_category)

    get "/sysaru-app/config.json"
    etag = response.headers["ETag"]
    open_category.update!(name: "Renamed Announcements")
    get "/sysaru-app/config.json", headers: { "If-None-Match" => etag }

    expect(response.status).to eq(200)
    expect(slider["title"]).to eq("Renamed Announcements")
  end

  describe "showPostParticipants" do
    def stored(value)
      SysaruApp::AppConfig.create!(
        brand_key: "sysaru",
        config_type: "feature_flags",
        config_key: "showPostParticipants",
        config_value: value,
        position: 0,
        enabled: true,
      )
    end

    %w[true false maybe].each do |value|
      it "keeps serving a stored #{value} exactly as before, slider off or on" do
        stored(value)
        expected = JSON.parse(value) rescue value

        get "/sysaru-app/config.json"
        expect(response.parsed_body["feature_flags"]["showPostParticipants"]).to eq(expected)

        choose(open_category)
        get "/sysaru-app/config.json"
        expect(response.parsed_body["feature_flags"]["showPostParticipants"]).to eq(expected)
      end
    end

    it "serves no key when it was never stored" do
      choose(open_category)

      get "/sysaru-app/config.json"

      expect(response.parsed_body["feature_flags"]).not_to have_key("showPostParticipants")
    end
  end
end
