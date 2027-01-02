# frozen_string_literal: true

require "rails_helper"
require_relative "../support/locked_article_helpers"

describe "Video posters and locked topics" do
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

  before do
    SiteSetting.sysaru_app_enabled = true
    SiteSetting.sysaru_app_video_thumbnails_enabled = true
    SiteSetting.authorized_extensions = "*"
    Jobs.run_immediately!
  end

  def topic_picture(post)
    Topic.find(post.topic_id).image_upload_id
  end

  def thumbnails_of(upload)
    TopicThumbnail.where(upload_id: upload.id)
  end

  def stored(post)
    Post.find(post.id).cooked
  end

  def expect_poster_used(post)
    expect(topic_picture(post)).to eq(poster.id)
    expect(thumbnails_of(poster)).to exist
    expect(stored(post)).to include("data-thumbnail-src")
    expect(stored(post)).to include(poster.sha1)
  end

  def expect_poster_hidden(post)
    expect(topic_picture(post)).to be_nil
    expect(thumbnails_of(poster)).to be_empty
    expect(stored(post)).not_to include(poster.sha1)
    expect(Upload.exists?(poster.id)).to eq(true)
  end

  describe "with the Pay plugin beside it" do
    before do
      skip "the Pay plugin is not here" unless real_pay?
      turn_on_pay
    end

    let(:plan) { give_plan(member) }
    let(:article) { write_topic(author, video_text(poster, video)) }

    it "sets no picture from a hidden video, and readers still get its poster" do
      lock_topic(article.topic_id, author, plan_ids: [plan.id])

      expect_poster_hidden(article)
      expect(stored(article)).not_to include(SysaruAppLockedArticles::MARKER)

      [nil, stranger].each do |reader|
        expect(cooked_for(article, reader)).not_to include(poster.sha1)
        expect(cooked_for(article, reader)).not_to include(SysaruAppLockedArticles::MARKER)
      end
      [member, staff, author].each do |reader|
        html = cooked_for(article, reader)
        expect(html).to include(SysaruAppLockedArticles::MARKER)
        expect(html).to include(video.sha1)
        expect(
          Nokogiri::HTML5.fragment(html).at_css("[data-thumbnail-src*='#{poster.sha1}']"),
        ).to be_present
      end
    end

    it "holds from the first moment when the topic is written locked" do
      give_plan(member)
      written =
        PostCreator.create!(
          staff,
          title: "An article locked from its first moment",
          raw: video_text(poster, video),
          category: Fabricate(:category).id,
          skip_validations: true,
          sysaru_pay_locked: "true",
          sysaru_pay_lock_plan_ids: [],
        )

      expect(SysaruPay::Lock.exists?(topic_id: written.topic_id)).to eq(true)
      expect_poster_hidden(written)
      expect(cooked_for(written, member)).to include(poster.sha1)
      expect(cooked_for(written, stranger)).not_to include(poster.sha1)
    end

    it "leaves an open topic as it was" do
      lock_topic(
        write_topic(author, "#{SysaruAppLockedArticles::OPENING} Another one.").topic_id,
        author,
      )

      expect_poster_used(article)
    end

    it "keeps the picture that stands in the opening" do
      raw = "![first|300x200](#{picture.short_url})\n\n#{video_text(poster, video)}"
      written = write_topic(author, raw)
      lock_topic(written.topic_id, author)

      expect(topic_picture(written)).to eq(picture.id)
      expect(thumbnails_of(poster)).to be_empty
      expect(stored(written)).not_to include(poster.sha1)
    end

    it "takes the poster when its address stands in the public text" do
      address = "#{Discourse.base_url_no_prefix}#{poster.url}"
      lock_topic(
        article.topic_id,
        author,
        description: "A film. Its cover is at #{address} for all.",
      )

      expect(topic_picture(article)).to eq(poster.id)
      expect(stored(article)).not_to include("data-thumbnail-src")
    end

    it "keeps a hidden reply's poster out of the stored text, and shows it to readers" do
      open_article =
        write_topic(author, "#{SysaruAppLockedArticles::OPENING} And a second line of it.")
      reply = write_reply(stranger, open_article.topic_id, video_text(poster, video))
      expect(stored(reply)).to include(poster.sha1)

      lock_topic(open_article.topic_id, author, plan_ids: [plan.id])

      expect_poster_hidden(reply)
      expect(cooked_for(reply, nil)).not_to include(poster.sha1)
      expect(cooked_for(reply, Fabricate(:user))).not_to include(poster.sha1)
      [member, staff, author, stranger].each do |reader|
        expect(cooked_for(reply, reader)).to include("data-thumbnail-src")
        expect(cooked_for(reply, reader)).to include(poster.sha1)
      end
    end

    it "keeps the hidden poster's file tied to its post" do
      lock_topic(article.topic_id, author)

      expect(UploadReference.where(target: article, upload_id: poster.id)).to exist
      expect(UploadReference.where(target: article, upload_id: video.id)).to exist
    end

    it "takes the picture away when Pay is turned on again, and gives it back when it is off" do
      lock_topic(article.topic_id, author)
      SiteSetting.sysaru_pay_enabled = false
      expect_poster_used(article)

      SiteSetting.sysaru_pay_enabled = true
      expect_poster_hidden(article)
    end

    it "gives the picture back when the lock is opened" do
      lock = lock_topic(article.topic_id, author)
      expect_poster_hidden(article)

      release_lock(lock)
      expect_poster_used(article)
    end

    it "counts a failing answer from Pay as locked" do
      expect_poster_used(article)
      allow(Rails.logger).to receive(:error)
      allow(SysaruPay::Locks).to receive(:fresh_lock_for).and_raise(StandardError, "down")

      CookedPostProcessor.new(Post.find(article.id)).update_post_image

      expect(topic_picture(article)).to be_nil
      expect(thumbnails_of(poster)).to be_empty
    end

    describe "the job for topics that were locked before" do
      let(:job) { Jobs::SysaruAppLockedTopicPictures.new }

      def spoil(post)
        Topic.where(id: post.topic_id).update_all(image_upload_id: poster.id)
        TopicThumbnail.find_or_create_for!(poster, max_width: 1024, max_height: 1024)
        SysaruPay::LockedCopy.where(post_id: post.id).update_all(
          "cooked = replace(cooked, 'data-thumbnail-src', 'data-gone')",
        )
        UploadReference.where(target: post, upload_id: poster.id).delete_all
      end

      it "works the picture out again and removes the old thumbnails" do
        lock_topic(article.topic_id, author, plan_ids: [plan.id])
        spoil(article)

        job.execute_onceoff({})

        expect_poster_hidden(article)
        expect(cooked_for(article, member)).to include("data-thumbnail-src")
        expect(cooked_for(article, stranger)).not_to include(poster.sha1)
        expect(UploadReference.where(target: article, upload_id: poster.id)).to exist
      end

      it "gives a hidden reply's readers the poster" do
        written =
          write_topic(author, "#{SysaruAppLockedArticles::OPENING} And a second line of it.")
        reply = write_reply(stranger, written.topic_id, video_text(poster, video))
        lock_topic(written.topic_id, author, plan_ids: [plan.id])
        spoil(reply)
        Topic.where(id: written.topic_id).update_all(image_upload_id: nil)

        job.execute_onceoff({})

        expect(cooked_for(reply, member)).to include("data-thumbnail-src")
        expect(cooked_for(reply, nil)).not_to include(poster.sha1)
      end

      it "leaves the thumbnails of an open topic with the same poster" do
        open_topic = write_topic(author, video_text(poster, video, opening: "An open one."))
        lock_topic(article.topic_id, author)
        Topic.where(id: article.topic_id).update_all(image_upload_id: poster.id)

        job.execute_onceoff({})

        expect(topic_picture(article)).to be_nil
        expect_poster_used(open_topic)
      end

      it "takes the picture away and goes on when one topic fails" do
        other =
          write_topic(
            author,
            video_text(poster, video, opening: "#{SysaruAppLockedArticles::OPENING} Two."),
          )
        [article, other].each do |post|
          lock_topic(post.topic_id, author)
          Topic.where(id: post.topic_id).update_all(image_upload_id: poster.id)
        end
        allow(Rails.logger).to receive(:error)
        allow(CookedPostProcessor).to receive(:new).and_wrap_original do |original, post, *rest|
          raise "broken" if post.id == article.id
          original.call(post, *rest)
        end

        job.execute_onceoff({})

        expect(topic_picture(article)).to be_nil
        expect(topic_picture(other)).to be_nil
        expect(Rails.logger).to have_received(:error).with(/locked topic picture failed/)
      end

      it "takes the poster from a deleted topic too" do
        lock_topic(article.topic_id, author)
        spoil(article)
        PostDestroyer.new(staff, Post.find(article.id)).destroy

        job.execute_onceoff({})

        expect(Topic.with_deleted.find(article.topic_id).image_upload_id).to be_nil
        expect(thumbnails_of(poster)).to be_empty
      end

      it "runs once by itself" do
        expect(Jobs::Onceoff.onceoff_job_klasses).to include(Jobs::SysaruAppLockedTopicPictures)
      end

      it "changes nothing while Pay is off" do
        lock_topic(article.topic_id, author)
        SiteSetting.sysaru_pay_enabled = false

        job.execute_onceoff({})

        expect_poster_used(article)
      end
    end
  end

  describe "without the real Pay plugin" do
    before { skip "the Pay plugin is here" if real_pay? }

    let(:article) { write_topic(author, video_text(poster, video)) }

    def stand_in(enabled: true, locked: ->(_topic_id) { nil }, full: true)
      pay = Module.new
      pay.define_singleton_method(:enabled?) { enabled }
      locks = Module.new
      if full
        locks.define_singleton_method(:fresh_lock_for) { |topic_id| locked.call(topic_id) }
        locks.define_singleton_method(:rendering_full?) { false }
        locks.define_singleton_method(:public_cooked) { |post| post.cooked }
        locks.define_singleton_method(:hide_other_quotes) { |cooked, _post| cooked }
        locks.define_singleton_method(:make_copy) { |_post| nil }
      end
      RSpec::Mocks::ConstantMutator.stub("SysaruPay", pay)
      RSpec::Mocks::ConstantMutator.stub("SysaruPay::Locks", locks)
      RSpec::Mocks::ConstantMutator.stub("SysaruPay::Lock", Class.new)
    end

    it "works as before when Pay is missing" do
      expect_poster_used(article)
      expect { Jobs::SysaruAppLockedTopicPictures.new.execute_onceoff({}) }.not_to raise_error
      expect_poster_used(article)
    end

    it "works as before when Pay is an older version" do
      stand_in(full: false)
      expect_poster_used(article)
    end

    it "works as before when Pay is off" do
      stand_in(enabled: false, locked: ->(_topic_id) { Object.new })
      expect_poster_used(article)
    end

    it "works as before for an open topic" do
      stand_in
      expect_poster_used(article)
    end

    it "takes nothing for a locked topic" do
      stand_in(locked: ->(_topic_id) { Object.new })
      expect_poster_hidden(article)
    end

    it "takes nothing when Pay cannot answer" do
      allow(Rails.logger).to receive(:error)
      stand_in(locked: ->(_topic_id) { raise "down" })
      expect_poster_hidden(article)
    end
  end
end
