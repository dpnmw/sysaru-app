# frozen_string_literal: true

module SysaruApp
  class StoriesBuilder
    STORY_COUNT_OPTIONS = [15, 30].freeze
    DEFAULT_STORY_COUNT = 15
    WINDOW_LOOKBACK_HOURS = { "today" => 24, "week" => 24 * 7 }.freeze
    DEFAULT_WINDOW = "today"

    VIDEO_URL_REGEX = /(?:src=["']|!\[.*?\]\()([^"'\s)]+\.(?:mp4|mov|webm)(?:\?[^"'\s)]*)?)/i

    YOUTUBE_PATTERNS = [
      %r{src=["'](?:https?:)?//(?:www\.)?youtube\.com/embed/([^"'?/]+)}i,
      %r{href=["'](?:https?://)?(?:www\.)?(?:youtube\.com/(?:watch\?v=|shorts/)|youtu\.be/)([^"'&\s]+)}i,
    ].freeze

    YOUTUBE_PLAINTEXT_REGEX =
      %r{(?:https?://)?(?:www\.)?(?:youtube\.com/(?:watch\?v=|shorts/)|youtu\.be/)([^\s<"'&]+)}i

    def initialize(guardian:, window: DEFAULT_WINDOW)
      @guardian = guardian
      @window = WINDOW_LOOKBACK_HOURS.key?(window) ? window : DEFAULT_WINDOW
    end

    def call
      hot_topics = fetch_hot_topics
      return { contributors: [] } if hot_topics.empty?

      category_names = Category.pluck(:id, :name).to_h
      @locked_ids = SysaruApp::MembershipLocks.locked_ids(hot_topics.map(&:id))

      grouped = hot_topics.group_by(&:user_id)
      ordered_user_ids = hot_topics.map(&:user_id).uniq.first(story_count)

      contributors = ordered_user_ids.map.with_index do |user_id, index|
        user_topics = grouped[user_id]
        next nil if user_topics.blank?

        user = user_topics.first.user
        next nil unless user

        {
          id: user.id,
          username: user.username,
          name: user.name,
          avatar_template: user.avatar_template,
          rank: index + 1,
          likes_received: user_topics.sum { |t| t.like_count.to_i },
          topic_count: user_topics.size,
          posts: user_topics.map { |t| serialize_topic(t, category_names) },
        }
      end.compact

      { contributors: contributors }
    end

    def settled?
      !@unsettled
    end

    private

    attr_reader :guardian, :window

    def lookback_hours
      WINDOW_LOOKBACK_HOURS.fetch(window)
    end

    def story_count
      raw =
        AppConfig
          .where(brand_key: "sysaru", config_type: "feature_flags", config_key: "storyCount")
          .pick(:config_value)
      n = raw.to_i
      STORY_COUNT_OPTIONS.include?(n) ? n : DEFAULT_STORY_COUNT
    end

    def fetch_limit
      [story_count * 4, 200].min
    end

    def fetch_hot_topics
      scope =
        Topic
          .listable_topics
          .visible
          .joins("JOIN topic_hot_scores ON topic_hot_scores.topic_id = topics.id")
          .where.not(user_id: Discourse::SYSTEM_USER_ID)
          .where("topics.bumped_at >= ?", lookback_hours.hours.ago)
          .includes(:first_post, :user, :category)
          .order("topic_hot_scores.score DESC")
          .limit(fetch_limit)

      scope = guardian.filter_allowed_categories(scope) if guardian
      scope.to_a
    end

    def serialize_topic(topic, category_names)
      first_post = topic.first_post
      locked = @locked_ids.include?(topic.id)
      cooked = SysaruApp::MembershipLocks.public_cooked(first_post, locked)
      note_unsettled(cooked, locked)
      video_info = extract_video_info(cooked)
      image_url = topic_image(topic, cooked, locked) || first_image_in(cooked)

      {
        id: topic.id,
        title: topic.title,
        excerpt: locked ? public_excerpt(first_post, cooked) : topic.excerpt.to_s,
        image_url: absolute_url(image_url),
        video_url: video_info[:video_url],
        youtube_id: video_info[:youtube_id],
        created_at: topic.created_at.iso8601,
        bumped_at: topic.bumped_at&.iso8601,
        like_count: topic.like_count.to_i,
        reply_count: topic.posts_count.to_i - 1,
        slug: topic.slug,
        category_name: category_names[topic.category_id],
      }
    end

    def topic_image(topic, cooked, locked)
      url = topic.image_url.presence
      return url unless locked && url

      sha1 = topic.image_upload&.sha1
      return if sha1.blank?

      url if [sha1, Upload.base62_sha1(sha1)].any? { |name| cooked.include?(name) }
    end

    def public_excerpt(first_post, cooked)
      return "" if cooked.blank?

      Post.excerpt(
        cooked,
        SiteSetting.topic_excerpt_maxlength,
        strip_links: true,
        strip_images: true,
        post: first_post,
      ).to_s
    end

    def note_unsettled(cooked, locked)
      return unless SysaruApp::MembershipLocks.available?

      noted = cooked.include?(SysaruApp::MembershipLocks::NOTE_CLASS)
      @unsettled = true if locked ? cooked.scan("<p").size < 2 : noted
    end

    def extract_video_info(cooked)
      return { video_url: nil, youtube_id: nil } if cooked.blank?

      if (m = cooked.match(VIDEO_URL_REGEX))
        return { video_url: absolute_url(m[1]), youtube_id: nil }
      end

      YOUTUBE_PATTERNS.each do |pattern|
        if (m = cooked.match(pattern))
          return { video_url: nil, youtube_id: m[1] }
        end
      end

      if (m = cooked.match(YOUTUBE_PLAINTEXT_REGEX))
        return { video_url: nil, youtube_id: m[1] }
      end

      { video_url: nil, youtube_id: nil }
    end

    def first_image_in(cooked)
      return nil if cooked.blank?
      m = cooked.match(/<img[^>]+src=["']([^"']+)["']/i)
      m && m[1]
    end

    def absolute_url(url)
      return nil if url.blank?
      return UrlHelper.absolute(Upload.short_url_to_url(url)) if url.start_with?("upload://")
      UrlHelper.absolute(url)
    rescue StandardError
      url
    end
  end
end
