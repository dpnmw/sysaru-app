# frozen_string_literal: true

module SysaruApp
  class RelatedTopics
    SOURCES = %w[suggested ai].freeze
    STYLES = %w[card full].freeze
    KEYS = %w[source style].freeze

    def self.for_reader
      { source: effective_source, style: stored_style }
    end

    def self.for_admin
      for_reader.merge(ai_available: ai_available?)
    end

    def self.update(input)
      unless input.respond_to?(:to_unsafe_h) || input.is_a?(Hash)
        return [I18n.t("sysaru_app.errors.related_topics_invalid")]
      end

      values = input.respond_to?(:to_unsafe_h) ? input.to_unsafe_h : input
      values = values.stringify_keys.slice(*KEYS)
      errors = []
      cleaned = {}

      if values.key?("source")
        source = values["source"].to_s
        if !SOURCES.include?(source)
          errors << I18n.t("sysaru_app.errors.related_topics_source")
        elsif source == "ai" && !ai_available?
          errors << I18n.t("sysaru_app.errors.related_topics_ai_unavailable")
        else
          cleaned[:source] = source
        end
      end

      if values.key?("style")
        style = values["style"].to_s
        if STYLES.include?(style)
          cleaned[:style] = style
        else
          errors << I18n.t("sysaru_app.errors.related_topics_style")
        end
      end

      return errors if errors.present?

      SiteSetting.sysaru_app_related_topics_source = cleaned[:source] if cleaned.key?(:source)
      SiteSetting.sysaru_app_related_topics_style = cleaned[:style] if cleaned.key?(:style)

      []
    end

    def self.ai_available?
      return false unless defined?(::DiscourseAi)
      return false unless SiteSetting.respond_to?(:ai_embeddings_semantic_related_topics_enabled)
      return false unless SiteSetting.ai_embeddings_semantic_related_topics_enabled
      return false unless SiteSetting.ai_embeddings_semantic_related_topics.to_i >= 1
      return false if SiteSetting.respond_to?(:discourse_ai_enabled) && !SiteSetting.discourse_ai_enabled

      true
    rescue StandardError
      false
    end

    def self.effective_source
      stored_source == "ai" && ai_available? ? "ai" : "suggested"
    end

    def self.stored_source
      source = SiteSetting.sysaru_app_related_topics_source.to_s
      SOURCES.include?(source) ? source : SOURCES.first
    end

    def self.stored_style
      style = SiteSetting.sysaru_app_related_topics_style.to_s
      STYLES.include?(style) ? style : STYLES.first
    end
  end
end
