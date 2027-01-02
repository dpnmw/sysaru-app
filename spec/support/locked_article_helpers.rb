# frozen_string_literal: true

module SysaruAppLockedArticles
  OPENING =
    "Every spring the beds behind the house tell a longer story than the calendar does, and this is the part " \
      "anyone may read about soil, water and the long wait for the first leaves to show in the cold ground."
  MARKER = "QUINCEONE"

  def real_pay?
    defined?(::SysaruPay::Locks) ? true : false
  end

  def turn_on_pay
    SiteSetting.sysaru_pay_enabled = true
  end

  def poster_link(poster, video)
    "![clip.mp4 poster:#{Discourse.base_url_no_prefix}#{poster.url}|video](#{video.short_url})"
  end

  def video_text(poster, video, opening: OPENING)
    "#{opening}\n\n#{MARKER} is where the film begins.\n\n#{poster_link(poster, video)}\n\nA closing line."
  end

  def write_topic(author, raw, category: Fabricate(:category))
    PostCreator.create!(
      author,
      title: "An article about the garden #{SecureRandom.hex(4)}",
      raw: raw,
      category: category.id,
      skip_validations: true,
    )
  end

  def write_reply(author, topic_id, raw)
    PostCreator.create!(author, topic_id: topic_id, raw: raw, skip_validations: true)
  end

  def lock_topic(topic_id, author, plan_ids: [], description: nil)
    lock =
      SysaruPay::Lock.create!(
        topic_id: topic_id,
        plan_ids: plan_ids,
        description: description,
        locked_by_id: author.id,
      )
    SysaruPay::Locks.reset_memo!
    SysaruPay::Locks.hold_back(topic_id)
    SysaruPay::Locks.render_topic(topic_id)
    lock
  end

  def release_lock(lock)
    lock.destroy!
    SysaruPay::Locks.reset_memo!
    SysaruPay::Locks.render_topic(lock.topic_id)
  end

  def give_plan(user)
    plan = Fabricate(:sp_plan)
    Fabricate(:sp_entitlement, user: user, plan: plan, price: Fabricate(:sp_price, plan: plan))
    plan
  end

  def cooked_for(post, user)
    SysaruPay::Locks.clear_store!
    PostSerializer.new(Post.find(post.id), scope: Guardian.new(user), root: false).as_json[:cooked]
  end
end
