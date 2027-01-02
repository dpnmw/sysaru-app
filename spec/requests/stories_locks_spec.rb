# frozen_string_literal: true

require "rails_helper"
require_relative "../support/locked_article_helpers"

describe "Stories and locked topics" do
  include SysaruAppLockedArticles

  fab!(:author) { Fabricate(:user, refresh_auto_groups: true) }
  fab!(:member, :user)
  fab!(:stranger, :user)
  fab!(:staff, :admin)
  fab!(:poster) { Fabricate(:image_upload, width: 1200, height: 1100, color: "red") }
  fab!(:picture) { Fabricate(:image_upload, width: 300, height: 200, color: "blue") }
  fab!(:video) do
    SiteSetting.authorized_extensions = "*"
    Fabricate(:video_upload)
  end

  let(:marker) { SysaruAppLockedArticles::MARKER }
  let(:text) do
    "A first line about the garden that stands on its own for a while, with soil, water and string in the shed by " \
      "the gate, and a word on the frost that comes late most years, then #{marker} in the middle of it. After " \
      "that come many more words about compost, old pots and seed trays that carry on well past the end of a third. " \
      "The last lines speak of rain on the glass roof, of the kettle in the corner and of a long wait for the sun."
  end

  before do
    SiteSetting.sysaru_app_enabled = true
    SiteSetting.sysaru_app_video_thumbnails_enabled = true
    SiteSetting.authorized_extensions = "*"
    Jobs.run_immediately!
    Discourse.cache.clear
  end

  def heat(post)
    DB.exec(<<~SQL, id: post.topic_id)
      INSERT INTO topic_hot_scores (topic_id, score, recent_likes, recent_posters, created_at, updated_at)
      VALUES (:id, 999, 1, 1, now(), now())
      ON CONFLICT (topic_id) DO UPDATE SET score = 999
    SQL
    post
  end

  def stories(reader = nil)
    reset!
    sign_in(reader) if reader
    get "/sysaru-app/stories.json", params: { window: "today" }
    expect(response.status).to eq(200)
    response.body
  end

  def row(post)
    response.parsed_body["contributors"]
      .flat_map { |contributor| contributor["posts"] }
      .find { |entry| entry["id"] == post.topic_id }
  end

  def saved_for
    times = []
    allow(Discourse.cache).to receive(:write).and_wrap_original do |original, key, value, **options|
      times << options[:expires_in] if key.start_with?("sa:stories:")
      original.call(key, value, **options)
    end
    yield
    times
  end

  def cache_control
    response.headers["Cache-Control"]
  end

  describe "with the Pay plugin beside it" do
    before do
      skip "the Pay plugin is not here" unless real_pay?
      turn_on_pay
    end

    let(:plan) { give_plan(member) }
    let(:article) { heat(write_topic(author, text)) }

    def expect_readers_get_the_text(post)
      [member, staff, author].each do |reader|
        reset!
        sign_in(reader)
        get "/t/#{post.topic_id}.json"
        expect(response.body).to include(marker)
      end
    end

    it "drops the saved answer when Pay is turned on again" do
      lock_topic(article.topic_id, author, plan_ids: [plan.id])
      SiteSetting.sysaru_pay_enabled = false
      expect(stories).to include(marker)
      expect(stories(stranger)).to include(marker)

      SiteSetting.sysaru_pay_enabled = true

      expect(stories).not_to include(marker)
      expect(row(article)["excerpt"]).to include("A first line about the garden")
      expect(stories(stranger)).not_to include(marker)
      expect_readers_get_the_text(article)
    end

    it "drops the saved answer when Pay is turned off" do
      lock_topic(article.topic_id, author)
      expect(stories).not_to include(marker)

      SiteSetting.sysaru_pay_enabled = false

      expect(stories).to include(marker)
    end

    it "drops the saved answer for a new lock and for an opened one" do
      article
      expect(stories).to include(marker)

      lock = lock_topic(article.topic_id, author, plan_ids: [plan.id])
      expect(stories).not_to include(marker)
      expect_readers_get_the_text(article)

      release_lock(lock)
      expect(stories).to include(marker)
    end

    it "sends only the public version while the stored text is still the full one" do
      raw = "#{text}\n\n#{poster_link(poster, video)}\n\n![late|300x200](#{picture.short_url})"
      written = heat(write_topic(author, raw))
      full = Post.find(written.id).cooked
      excerpt = Topic.find(written.topic_id).excerpt
      lock_topic(written.topic_id, author, description: "What the garden does in spring.")
      Post.where(id: written.id).update_all(cooked: full)
      Topic.where(id: written.topic_id).update_all(excerpt: excerpt, image_upload_id: poster.id)

      body = stories

      expect(body).not_to include(marker)
      expect(body).not_to include(video.sha1)
      expect(row(written)["video_url"]).to be_nil
      expect(row(written)["excerpt"]).to include("What the garden does in spring.")
    end

    it "keeps the picture of the opening for everyone" do
      written = heat(write_topic(author, "![first|300x200](#{picture.short_url})\n\n#{text}"))
      lock_topic(written.topic_id, author)

      stories

      expect(row(written)["image_url"]).to be_present
      expect(row(written)["image_url"]).to eq(
        UrlHelper.absolute(Topic.find(written.topic_id).image_url),
      )
    end

    it "saves for a minute only while the stored text has not caught up" do
      lock_topic(article.topic_id, author)
      expect(saved_for { stories }).to eq([15.minutes])
      SysaruPay::Lock.delete_all
      SysaruPay::Lock.forget_cache
      SysaruPay::Locks.reset_memo!

      expect(saved_for { stories }).to eq([1.minute])
    end

    it "does not save an answer when the locks changed while it was made" do
      article
      allow(SysaruApp::StoriesBuilder).to receive(:new).and_wrap_original do |original, **options|
        lock_topic(article.topic_id, author) unless SysaruPay::Lock.exists?
        original.call(**options)
      end

      expect(saved_for { stories }).to eq([])
    end

    it "sends and saves nothing of a topic when Pay cannot answer" do
      article
      allow(Rails.logger).to receive(:error)
      allow(SysaruPay::Lock).to receive(:where).and_raise(StandardError, "down")
      allow(SysaruPay::Lock).to receive(:pick).and_raise(StandardError, "down")

      expect(stories).not_to include(marker)
      expect(cache_control).to include("private")
      allow(SysaruPay::Lock).to receive(:where).and_call_original
      allow(SysaruPay::Lock).to receive(:pick).and_call_original
      expect(stories).to include(marker)
    end

    it "lets no shared cache keep the answer once a lock exists, with Pay on or off" do
      article
      stories
      expect(cache_control).to include("public")
      expect(cache_control).to include("max-age=60")

      lock_topic(article.topic_id, author)
      [true, false].each do |on|
        SiteSetting.sysaru_pay_enabled = on
        [nil, stranger, member].each do |reader|
          stories(reader)
          expect(cache_control).to include("private")
          expect(cache_control).not_to include("public")
          expect(cache_control).to include("max-age=0")
        end
      end
    end

    it "keeps an answer saved while nothing changes" do
      lock_topic(article.topic_id, author)
      stories
      allow(SysaruApp::StoriesBuilder).to receive(:new).and_call_original

      stories

      expect(SysaruApp::StoriesBuilder).not_to have_received(:new)
    end
  end

  describe "without the real Pay plugin" do
    before { skip "the Pay plugin is here" if real_pay? }

    it "answers, saves and may be shared as before" do
      article = heat(write_topic(author, text))

      expect(stories).to include(marker)
      expect(row(article)["excerpt"]).to eq(Topic.find(article.topic_id).excerpt)
      expect(cache_control).to include("public")
      expect(cache_control).to include("max-age=60")
      expect(Discourse.cache.exist?("sa:stories:v4:today:anon")).to eq(true)
    end

    it "answers as before beside an older Pay" do
      RSpec::Mocks::ConstantMutator.stub("SysaruPay", Module.new)
      heat(write_topic(author, text))

      expect(stories).to include(marker)
      expect(cache_control).to include("public")
      expect(Discourse.cache.exist?("sa:stories:v4:today:anon")).to eq(true)
    end
  end
end
