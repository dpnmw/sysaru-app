# frozen_string_literal: true

module Jobs
  class SysaruAppLockedTopicPictures < ::Jobs::Onceoff
    def execute_onceoff(_args)
      return unless SysaruApp::MembershipLocks.on?

      Post
        .with_deleted
        .where(topic_id: ::SysaruPay::Lock.select(:topic_id))
        .where("raw LIKE '%poster:%'")
        .find_each { |post| work_out_again(post) }
    end

    private

    def work_out_again(post)
      topic = Topic.with_deleted.find_by(id: post.topic_id)
      return unless topic

      before = topic.image_upload_id
      if post.trashed? || topic.trashed?
        take_poster_away(post, topic)
      else
        CookedPostProcessor.new(post).update_post_image if post.is_first_post?
        ::SysaruPay::Locks.make_copy(post)
        post.link_post_uploads(fragments: reader_version(post))
      end
      SysaruApp::VideoThumbnailPatch.forget_thumbnails(before) if post.is_first_post?
    rescue StandardError => e
      Rails.logger.error(
        "[SysaruApp] locked topic picture failed for post #{post.id}, the picture is taken away: #{e.class}: #{e.message}",
      )
      if post.is_first_post?
        Topic.with_deleted.where(id: post.topic_id).update_all(image_upload_id: nil)
      end
    end

    def take_poster_away(post, topic)
      url = SysaruApp::VideoThumbnailPatch.poster_url(post.raw)
      return unless url && post.is_first_post?

      upload = SysaruApp::VideoThumbnailPatch.find_upload(url)
      return unless upload && topic.image_upload_id == upload.id
      return if SysaruApp::VideoThumbnailPatch.in_public_text?(url, post.cooked)

      topic.update_column(:image_upload_id, nil)
    end

    def reader_version(post)
      copy = ::SysaruPay::LockedCopy.find_by(post_id: post.id)
      copy && Nokogiri::HTML5.fragment(copy.cooked)
    end
  end
end
