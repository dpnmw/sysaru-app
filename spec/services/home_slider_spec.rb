# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::HomeSlider do
  fab!(:group)
  fab!(:member, :user)
  fab!(:category) { Fabricate(:category, name: "Open Announcements") }
  fab!(:secret_category) { Fabricate(:private_category, group: group) }

  before do
    SiteSetting.sysaru_app_home_slider_enabled = true
    SiteSetting.sysaru_app_home_slider_category = category.id.to_s
  end

  describe ".for_reader" do
    it "gives nothing to a reader with no guardian" do
      expect(described_class.for_reader(nil)).to be_nil
    end

    it "gives the slider to an anonymous guardian for a public category" do
      expect(described_class.for_reader(Guardian.new)).to eq(
        style: "full",
        category_id: category.id,
        title: "Open Announcements",
        count: 5,
      )
    end

    it "gives nothing to a member who cannot see a private category" do
      SiteSetting.sysaru_app_home_slider_category = secret_category.id.to_s

      expect(described_class.for_reader(Guardian.new(member))).to be_nil
    end

    it "gives the slider to a member of the group" do
      SiteSetting.sysaru_app_home_slider_category = secret_category.id.to_s
      group.add(member)

      expect(described_class.for_reader(Guardian.new(member))[:category_id]).to eq(
        secret_category.id,
      )
    end

    it "gives nothing when the setting holds a value that is not a category id" do
      SiteSetting.sysaru_app_home_slider_category = "abc"

      expect(described_class.for_reader(Guardian.new)).to be_nil
    end
  end

  describe ".plain_title" do
    it "returns text unchanged when it is already plain" do
      expect(described_class.plain_title("Featured")).to eq("Featured")
    end

    it "removes tags and script content" do
      expect(described_class.plain_title("<script>x()</script><i>Hi</i>")).to eq("Hi")
    end

    it "turns an escaped tag back into nothing harmful" do
      expect(described_class.plain_title("&lt;b&gt;Hi")).to eq("bHi")
    end

    it "cuts at 60 characters" do
      expect(described_class.plain_title("b" * 90).length).to eq(60)
    end

    it "gives an empty string for nil" do
      expect(described_class.plain_title(nil)).to eq("")
    end
  end

  describe ".update" do
    it "accepts string keyed hashes" do
      expect(described_class.update("style" => "card")).to eq([])
      expect(SiteSetting.sysaru_app_home_slider_style).to eq("card")
    end

    it "ignores keys it does not own" do
      expect(described_class.update("style" => "card", "sysaru_app_enabled" => "false")).to eq([])
      expect(SiteSetting.sysaru_app_enabled).to eq(true)
    end
  end
end
