# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::AdminFeaturesController do
  fab!(:admin)
  fab!(:member, :user)
  fab!(:category) { Fabricate(:category, name: "Open Announcements") }

  before { SiteSetting.sysaru_app_enabled = true }

  def save(values)
    put "/admin/plugins/sysaru-app/features/flags.json", params: { home_slider: values }
  end

  def version
    PluginStore.get("sysaru_app", "config_version:sysaru") || 0
  end

  context "as an admin" do
    before { sign_in(admin) }

    it "reads the slider with its defaults" do
      get "/admin/plugins/sysaru-app/features/flags.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["home_slider"]).to eq(
        "enabled" => false,
        "style" => "full",
        "category_id" => nil,
        "title" => "",
        "count" => 5,
      )
    end

    it "saves every value and answers with what it stored" do
      before_version = version

      save(enabled: "true", style: "card", category_id: category.id, title: "Featured", count: "8")

      expect(response.status).to eq(200)
      expect(response.parsed_body["home_slider"]).to eq(
        "enabled" => true,
        "style" => "card",
        "category_id" => category.id,
        "title" => "Featured",
        "count" => 8,
      )
      expect(SiteSetting.sysaru_app_home_slider_enabled).to eq(true)
      expect(SiteSetting.sysaru_app_home_slider_style).to eq("card")
      expect(SiteSetting.sysaru_app_home_slider_category.to_i).to eq(category.id)
      expect(version).to eq(before_version + 1)
    end

    it "saves one value without touching the others" do
      SiteSetting.sysaru_app_home_slider_title = "Kept"

      save(style: "card")

      expect(SiteSetting.sysaru_app_home_slider_style).to eq("card")
      expect(SiteSetting.sysaru_app_home_slider_title).to eq("Kept")
    end

    it "clears the category" do
      SiteSetting.sysaru_app_home_slider_category = category.id.to_s

      save(category_id: "")

      expect(response.status).to eq(200)
      expect(response.parsed_body["home_slider"]["category_id"]).to be_nil
    end

    it "refuses a style that is not Full picture or Card" do
      save(style: "carousel")

      expect(response.status).to eq(422)
      expect(SiteSetting.sysaru_app_home_slider_style).to eq("full")
    end

    it "refuses a category that does not exist" do
      save(category_id: category.id + 1000)

      expect(response.status).to eq(422)
      expect(SiteSetting.sysaru_app_home_slider_category.to_s).to eq("")
    end

    it "refuses a category id that is not a number" do
      save(category_id: "1; drop")

      expect(response.status).to eq(422)
    end

    it "refuses a count that is not a number" do
      save(count: "many")

      expect(response.status).to eq(422)
      expect(SiteSetting.sysaru_app_home_slider_count).to eq(5)
    end

    it "holds a count to 3 and 10" do
      save(count: "1")
      expect(SiteSetting.sysaru_app_home_slider_count).to eq(3)

      save(count: "99")
      expect(SiteSetting.sysaru_app_home_slider_count).to eq(10)

      save(count: "-4")
      expect(SiteSetting.sysaru_app_home_slider_count).to eq(3)
    end

    it "stores nothing when any one value is bad" do
      save(enabled: "true", style: "card", count: "many")

      expect(response.status).to eq(422)
      expect(SiteSetting.sysaru_app_home_slider_enabled).to eq(false)
      expect(SiteSetting.sysaru_app_home_slider_style).to eq("full")
    end

    it "does not move the config version when a save is refused" do
      before_version = version

      save(style: "carousel")

      expect(version).to eq(before_version)
    end

    it "keeps a title to plain text" do
      save(title: "<b>Hot</b> <script>alert(1)</script>news & more")

      stored = response.parsed_body["home_slider"]["title"]
      expect(stored).to eq("Hot news & more")
      expect(stored).not_to match(/[<>]/)
    end

    it "keeps a title to 60 characters" do
      save(title: "a" * 200)

      expect(SiteSetting.sysaru_app_home_slider_title.length).to eq(60)
    end

    it "collapses line breaks and control characters in a title" do
      save(title: "One\n\ttwo\u0007three")

      expect(SiteSetting.sysaru_app_home_slider_title).to eq("One two three")
    end

    it "refuses a home_slider that is not a set of values" do
      put "/admin/plugins/sysaru-app/features/flags.json", params: { home_slider: "on" }

      expect(response.status).to eq(422)
    end

    it "still lists showPostParticipants among the flags" do
      SysaruApp::AppConfig.create!(
        brand_key: "sysaru",
        config_type: "feature_flags",
        config_key: "showPostParticipants",
        config_value: "true",
        position: 0,
        enabled: true,
      )

      get "/admin/plugins/sysaru-app/features/flags.json"

      keys = response.parsed_body["flags"].map { |flag| flag["config_key"] }
      expect(keys).to include("showPostParticipants")
    end
  end

  context "as a member" do
    before { sign_in(member) }

    it "cannot save the slider" do
      save(enabled: "true", style: "card")

      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_home_slider_enabled).to eq(false)
      expect(SiteSetting.sysaru_app_home_slider_style).to eq("full")
    end

    it "cannot read the slider settings" do
      get "/admin/plugins/sysaru-app/features/flags.json"

      expect(response.status).to eq(404)
    end
  end

  context "signed out" do
    it "cannot save the slider" do
      save(enabled: "true")

      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_home_slider_enabled).to eq(false)
    end
  end
end
