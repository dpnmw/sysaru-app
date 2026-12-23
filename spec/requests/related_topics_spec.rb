# frozen_string_literal: true

require "rails_helper"

describe "Related Topics setting" do
  fab!(:admin)
  fab!(:member, :user)

  before { SiteSetting.sysaru_app_enabled = true }

  def served
    response.parsed_body["related_topics"]
  end

  def save(values)
    put "/admin/plugins/sysaru-app/features/flags.json", params: { related_topics: values }
  end

  def with_ai(available)
    allow(SysaruApp::RelatedTopics).to receive(:ai_available?).and_return(available)
  end

  describe "the config the app reads" do
    it "serves suggested topics as cards by default, signed out" do
      get "/sysaru-app/config.json"

      expect(response.status).to eq(200)
      expect(served).to eq("source" => "suggested", "style" => "card")
    end

    it "serves the same to a signed in member" do
      sign_in(member)
      get "/sysaru-app/config.json"

      expect(served).to eq("source" => "suggested", "style" => "card")
    end

    it "serves what was stored when AI related is available" do
      with_ai(true)
      SiteSetting.sysaru_app_related_topics_source = "ai"
      SiteSetting.sysaru_app_related_topics_style = "full"
      get "/sysaru-app/config.json"

      expect(served).to eq("source" => "ai", "style" => "full")
    end

    it "serves suggested when AI related is stored but no longer available" do
      with_ai(false)
      SiteSetting.sysaru_app_related_topics_source = "ai"
      get "/sysaru-app/config.json"

      expect(served).to eq("source" => "suggested", "style" => "card")
    end

    it "changes the etag when the answer changes" do
      get "/sysaru-app/config.json"
      first = response.headers["ETag"]
      SiteSetting.sysaru_app_related_topics_style = "full"
      get "/sysaru-app/config.json"

      expect(response.headers["ETag"]).not_to eq(first)
    end

    it "answers 304 for the same answer" do
      get "/sysaru-app/config.json"
      get "/sysaru-app/config.json", headers: { "If-None-Match" => response.headers["ETag"] }

      expect(response.status).to eq(304)
    end
  end

  describe "the admin card" do
    context "as an admin" do
      before { sign_in(admin) }

      it "reads the values and whether AI related can be picked" do
        with_ai(false)
        get "/admin/plugins/sysaru-app/features/flags.json"

        expect(response.parsed_body["related_topics"]).to eq(
          "source" => "suggested",
          "style" => "card",
          "ai_available" => false,
        )
      end

      it "saves a style and answers with what it stored" do
        save(style: "full")

        expect(response.status).to eq(200)
        expect(response.parsed_body["related_topics"]["style"]).to eq("full")
        expect(SiteSetting.sysaru_app_related_topics_style).to eq("full")
      end

      it "saves AI related when it is available" do
        with_ai(true)
        save(source: "ai")

        expect(response.status).to eq(200)
        expect(SiteSetting.sysaru_app_related_topics_source).to eq("ai")
      end

      it "refuses AI related when it is not available and stores nothing" do
        with_ai(false)
        save(source: "ai", style: "full")

        expect(response.status).to eq(422)
        expect(SiteSetting.sysaru_app_related_topics_source).to eq("suggested")
        expect(SiteSetting.sysaru_app_related_topics_style).to eq("card")
      end

      it "refuses a source and a style it does not know" do
        save(source: "random")
        expect(response.status).to eq(422)

        save(style: "wide")
        expect(response.status).to eq(422)
        expect(SiteSetting.sysaru_app_related_topics_style).to eq("card")
      end

      it "refuses a value that is not a set of settings" do
        put "/admin/plugins/sysaru-app/features/flags.json", params: { related_topics: "full" }

        expect(response.status).to eq(422)
      end
    end

    it "is not reachable by a member" do
      sign_in(member)
      save(style: "full")

      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_related_topics_style).to eq("card")
    end
  end
end
