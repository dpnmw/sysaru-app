# frozen_string_literal: true

module ::SysaruApp
  module VideoThumbnailPatch
    POSTER = /poster:(\S+?)(?:\s|\|)/
    VIDEO_FILE = /\.(mp4|mov|webm|avi)(\?.*)?$/i

    def self.poster_url(raw)
      raw&.match(POSTER)&.[](1).presence
    end

    def self.local_path(poster_url)
      poster_url.sub(%r{\Ahttps?://[^/]+}, "")
    end

    def self.find_upload(poster_url)
      clean_url = local_path(poster_url)
      upload = Upload.find_by("url LIKE ?", "%#{clean_url}")

      if upload.nil?
        sha1_match = clean_url.match(%r{/([a-f0-9]{40})\.\w+$})
        upload = Upload.find_by(sha1: sha1_match[1]) if sha1_match
      end

      return nil if upload&.url&.match?(VIDEO_FILE)

      upload
    end

    def self.in_public_text?(poster_url, doc)
      path = local_path(poster_url)
      path.present? && (doc.is_a?(String) ? doc : doc.to_html).include?(path)
    end

    def self.add_to_videos(doc, upload)
      doc.css(".video-placeholder-container").each do |container|
        next if container["data-thumbnail-src"].present?

        full_poster_url = UrlHelper.cook_url(
          upload.url,
          secure: upload.secure?,
          local: true,
        )

        container["data-thumbnail-src"] = full_poster_url
        container["style"] = "cursor: pointer; background-image: url(\"#{full_poster_url}\");"

        unless container.at_css("img.sysaru-poster-ref")
          ref_img = Nokogiri::XML::Node.new("img", doc)
          ref_img["src"] = full_poster_url
          ref_img["class"] = "sysaru-poster-ref"
          ref_img["style"] = "display: none;"
          ref_img["aria-hidden"] = "true"
          container.add_child(ref_img)
        end
      end
    end

    def self.show_to_readers(doc, post)
      return unless SiteSetting.sysaru_app_video_thumbnails_enabled
      return unless SysaruApp::MembershipLocks.rendering_for_readers?
      return unless (url = poster_url(post.raw))

      upload = find_upload(url)
      add_to_videos(doc, upload) if upload
    rescue StandardError => e
      Rails.logger.error("[SysaruApp] poster for readers failed: #{e.class}: #{e.message}")
    end

    def self.forget_thumbnails(upload_id)
      return if upload_id.nil? || Topic.with_deleted.exists?(image_upload_id: upload_id)

      TopicThumbnail.where(upload_id: upload_id).delete_all
    end

    def update_post_image
      super

      return unless SiteSetting.sysaru_app_video_thumbnails_enabled

      poster_url = VideoThumbnailPatch.poster_url(@post.raw)
      return unless poster_url

      upload = VideoThumbnailPatch.find_upload(poster_url)
      return unless upload

      locked = SysaruApp::MembershipLocks.locked?(@post.topic_id)
      if locked && !VideoThumbnailPatch.in_public_text?(poster_url, @doc)
        VideoThumbnailPatch.forget_thumbnails(upload.id)
        return
      end

      if @post.is_first_post?
        should_set = false

        if @post.topic.image_upload_id.blank?
          should_set = true
        else
          existing = Upload.find_by(id: @post.topic.image_upload_id)
          should_set = existing.nil? || existing.url.match?(VIDEO_FILE)
        end

        if should_set
          @post.topic.update_column(:image_upload_id, upload.id)

          extra_sizes =
            ThemeModifierHelper.new(
              theme_ids: Theme.user_selectable.pluck(:id),
            ).topic_thumbnail_sizes
          @post.topic.generate_thumbnails!(extra_sizes: extra_sizes)
        end
      end

      inject_poster_into_cooked(upload) unless locked
    end

    private

    def inject_poster_into_cooked(upload)
      doc = @doc || Nokogiri::HTML5.fragment(@post.cooked)
      VideoThumbnailPatch.add_to_videos(doc, upload)
      @post.update_column(:cooked, doc.to_html) if @post.cooked != doc.to_html
    end
  end

  module VideoPosterUploads
    def link_post_uploads(fragments: nil)
      super(fragments: sysaru_app_with_hidden_poster(fragments))
    end

    private

    def sysaru_app_with_hidden_poster(fragments)
      return fragments unless SiteSetting.sysaru_app_video_thumbnails_enabled
      return fragments unless (url = VideoThumbnailPatch.poster_url(raw))
      return fragments unless SysaruApp::MembershipLocks.locked?(topic_id)
      return fragments unless (upload = VideoThumbnailPatch.find_upload(url))

      html = fragments ? fragments.to_html : cooked.to_s
      linked = Nokogiri::HTML5.fragment(html)
      image = Nokogiri::XML::Node.new("img", linked)
      image["src"] = upload.url
      linked.add_child(image)
      linked
    rescue StandardError => e
      Rails.logger.error("[SysaruApp] linking a hidden poster failed: #{e.class}: #{e.message}")
      fragments
    end
  end
end

unless CookedPostProcessor.include?(SysaruApp::VideoThumbnailPatch)
  CookedPostProcessor.prepend(SysaruApp::VideoThumbnailPatch)
end

Post.prepend(SysaruApp::VideoPosterUploads) unless Post.include?(SysaruApp::VideoPosterUploads)
