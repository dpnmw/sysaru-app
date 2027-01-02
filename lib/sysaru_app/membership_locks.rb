# frozen_string_literal: true

module ::SysaruApp
  module MembershipLocks
    NEEDED = %i[fresh_lock_for rendering_full? public_cooked hide_other_quotes make_copy].freeze
    NOTE_CLASS = "sp-locked-note"

    State =
      Struct.new(:stamp, :locks, :known) do
        def shareable?
          known && !locks
        end
      end

    def self.available?
      return false unless defined?(::SysaruPay::Locks) && defined?(::SysaruPay::Lock)

      ::SysaruPay.respond_to?(:enabled?) &&
        NEEDED.all? { |name| ::SysaruPay::Locks.respond_to?(name) }
    end

    def self.on?
      available? && ::SysaruPay.enabled?
    end

    def self.locked?(topic_id)
      on? && ::SysaruPay::Locks.fresh_lock_for(topic_id).present?
    rescue StandardError => e
      failed("locked?", e)
      true
    end

    def self.locked_ids(topic_ids)
      return [] unless on?

      ::SysaruPay::Lock.where(topic_id: topic_ids).pluck(:topic_id)
    rescue StandardError => e
      failed("locked_ids", e)
      topic_ids
    end

    def self.rendering_for_readers?
      on? && ::SysaruPay::Locks.rendering_full?
    rescue StandardError => e
      failed("rendering_for_readers?", e)
      false
    end

    def self.public_cooked(post, locked)
      return "" if post.nil?
      return noted(::SysaruPay::Locks.public_cooked(post).to_s) if locked

      on? ? ::SysaruPay::Locks.hide_other_quotes(post.cooked.to_s, post) : post.cooked.to_s
    rescue StandardError => e
      failed("public_cooked", e)
      ""
    end

    def self.noted(cooked)
      cooked.include?(NOTE_CLASS) ? cooked : ""
    end

    def self.state
      return State.new(nil, false, true) unless available?

      count, newest, changed =
        ::SysaruPay::Lock.pick(
          Arel.sql("COUNT(*)"),
          Arel.sql("MAX(id)"),
          Arel.sql("MAX(updated_at)"),
        )
      stamp = [on? ? "on" : "off", count, newest.to_i, changed.to_f].join(":")
      State.new(stamp, count.to_i.positive?, true)
    rescue StandardError => e
      failed("state", e)
      State.new("unknown", true, false)
    end

    def self.failed(where, error)
      Rails.logger.error(
        "[SysaruApp] asking Pay about a lock failed in #{where}, counted as locked: #{error.class}: #{error.message}",
      )
    end
  end
end
