# frozen_string_literal: true

module SysaruApp
  # Builds the Trending Stories bar payload for the mobile app.
  #
  # Sources hot topics from Discourse core's `topic_hot_scores` table (the
  # same join that powers `/hot.json`), groups them by author, and returns
  # a contributor-shaped JSON the mobile story bar already understands.
  # Replaces the previous weekly-leaderboard implementation — same response
  # shape, different selection signal.
  #
  # Why this shape:
  # - `topic_hot_scores` is the authoritative ranking; we ride Discourse's
  #   tuned algorithm without reimplementing it.
  # - Grouping by author preserves the existing story-bar UX (one circle
  #   per person, multiple stories inside if they authored multiple hot
  #   topics). No client-side reshape needed.
  # - Each author's stories are exactly the hot topics they wrote, in
  #   hot-rank order. No backfill — the bar honestly represents "what's
  #   hot," not "look how much these people post."
  #
  # Video extraction is the same regex set the previous builder used — kept
  # verbatim so the client's StoryViewer continues to play videos and
  # YouTube embeds without behavior changes.
  class StoriesBuilder
    # Number of stories (contributors) to surface — admin-set in the Features
    # tab via the storyCount flag. Anything outside the allowed set falls back
    # to the default.
    STORY_COUNT_OPTIONS = [15, 30, 50].freeze
    DEFAULT_STORY_COUNT = 15
    # Stories window — topics surface in the bar based on recent activity
    # (bumped_at), not creation date. An old topic with a fresh reply burst
    # shows up; a quiet topic created yesterday with no engagement does not.
    # Two windows are exposed: `today` (24h, default) and `week` (7d).
    WINDOW_LOOKBACK_HOURS = { "today" => 24, "week" => 24 * 7 }.freeze
    DEFAULT_WINDOW = "today"

    # mp4/mov/webm in <video src=...> or markdown ![](...).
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

      # Group hot topics by author, preserving hot-rank order. The first
      # appearance of an author keeps that author's slot in the rank.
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
          # `likes_received` and `topic_count` were leaderboard-era stats. We
          # keep the keys so the client shape stays stable, but populate them
          # from what we can compute over the user's hot topics in this
          # payload. Useful as engagement signal even though they're no
          # longer per-week leaderboard totals.
          likes_received: user_topics.sum { |t| t.like_count.to_i },
          topic_count: user_topics.size,
          posts: user_topics.map { |t| serialize_topic(t, category_names) },
        }
      end.compact

      { contributors: contributors }
    end

    private

    attr_reader :guardian, :window

    def lookback_hours
      WINDOW_LOOKBACK_HOURS.fetch(window)
    end

    # Admin-configured story count (Features tab → storyCount). Defaults to 15;
    # anything outside the allowed options falls back to the default.
    def story_count
      raw =
        AppConfig
          .where(brand_key: "sysaru", config_type: "feature_flags", config_key: "storyCount")
          .pick(:config_value)
      n = raw.to_i
      STORY_COUNT_OPTIONS.include?(n) ? n : DEFAULT_STORY_COUNT
    end

    # Over-fetch so author-dedup still fills the bar. ~4x the target, capped so
    # the query stays bounded (topic_hot_scores holds up to ~1000 rows).
    def fetch_limit
      [story_count * 4, 200].min
    end

    # Pull more hot topics than the story count so author-dedup still yields a
    # full bar (see fetch_limit).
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
      cooked = first_post&.cooked || ""
      video_info = extract_video_info(cooked)
      image_url = topic.image_url.presence || first_image_in(cooked)

      {
        id: topic.id,
        title: topic.title,
        excerpt: topic.excerpt.to_s,
        image_url: absolute_url(image_url),
        video_url: video_info[:video_url],
        youtube_id: video_info[:youtube_id],
        created_at: topic.created_at.iso8601,
        # bumped_at = last activity timestamp (new post, OP edit, etc.).
        # Used by the client to show "Updated <time>" alongside the original
        # posting date when the topic has had activity since creation.
        bumped_at: topic.bumped_at&.iso8601,
        like_count: topic.like_count.to_i,
        reply_count: topic.posts_count.to_i - 1,
        slug: topic.slug,
        category_name: category_names[topic.category_id],
      }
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
