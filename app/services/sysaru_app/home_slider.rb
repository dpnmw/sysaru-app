# frozen_string_literal: true

module SysaruApp
  class HomeSlider
    STYLES = %w[full card].freeze
    MIN_COUNT = 3
    MAX_COUNT = 10
    MAX_TITLE_LENGTH = 60
    KEYS = %w[enabled style category_id title count].freeze

    def self.for_reader(guardian)
      return nil unless SiteSetting.sysaru_app_home_slider_enabled

      category = chosen_category
      return nil unless category && guardian&.can_see_category?(category)

      {
        style: stored_style,
        category_id: category.id,
        title: stored_title.presence || category.name,
        count: stored_count,
      }
    end

    def self.for_admin
      {
        enabled: SiteSetting.sysaru_app_home_slider_enabled,
        style: stored_style,
        category_id: chosen_category&.id,
        title: stored_title,
        count: stored_count,
      }
    end

    def self.update(input)
      unless input.respond_to?(:to_unsafe_h) || input.is_a?(Hash)
        return [I18n.t("sysaru_app.errors.home_slider_invalid")]
      end

      values = input.respond_to?(:to_unsafe_h) ? input.to_unsafe_h : input
      values = values.stringify_keys.slice(*KEYS)
      errors = []
      cleaned = {}

      if values.key?("enabled")
        cleaned[:enabled] = ActiveModel::Type::Boolean.new.cast(values["enabled"]) ? true : false
      end

      if values.key?("style")
        style = values["style"].to_s
        if STYLES.include?(style)
          cleaned[:style] = style
        else
          errors << I18n.t("sysaru_app.errors.home_slider_style")
        end
      end

      if values.key?("category_id")
        raw = values["category_id"]
        if raw.blank?
          cleaned[:category] = ""
        elsif raw.to_s.match?(/\A\d+\z/) && Category.exists?(id: raw.to_i)
          cleaned[:category] = raw.to_i
        else
          errors << I18n.t("sysaru_app.errors.home_slider_category")
        end
      end

      cleaned[:title] = plain_title(values["title"]) if values.key?("title")

      if values.key?("count")
        raw = values["count"]
        if raw.to_s.match?(/\A-?\d+\z/)
          cleaned[:count] = raw.to_i.clamp(MIN_COUNT, MAX_COUNT)
        else
          errors << I18n.t("sysaru_app.errors.home_slider_count")
        end
      end

      return errors if errors.present?

      SiteSetting.sysaru_app_home_slider_enabled = cleaned[:enabled] if cleaned.key?(:enabled)
      SiteSetting.sysaru_app_home_slider_style = cleaned[:style] if cleaned.key?(:style)
      SiteSetting.sysaru_app_home_slider_category = cleaned[:category] if cleaned.key?(:category)
      SiteSetting.sysaru_app_home_slider_title = cleaned[:title] if cleaned.key?(:title)
      SiteSetting.sysaru_app_home_slider_count = cleaned[:count] if cleaned.key?(:count)

      []
    end

    def self.plain_title(raw)
      text = raw.to_s.gsub(/[[:cntrl:]]/, " ")
      text = text.gsub(%r{<(script|style)\b.*?</\1\s*>}mi, "")
      text = Rails::Html::FullSanitizer.new.sanitize(text).to_s
      text = CGI.unescapeHTML(text)
      text = text.gsub(/[<>]/, "").gsub(/[[:cntrl:]]/, " ")
      text.squish.first(MAX_TITLE_LENGTH).strip
    end

    def self.chosen_category
      id = SiteSetting.sysaru_app_home_slider_category.to_s
      return nil unless id.match?(/\A\d+\z/) && id.to_i > 0
      Category.find_by(id: id.to_i)
    end

    def self.stored_style
      style = SiteSetting.sysaru_app_home_slider_style.to_s
      STYLES.include?(style) ? style : STYLES.first
    end

    def self.stored_title
      plain_title(SiteSetting.sysaru_app_home_slider_title)
    end

    def self.stored_count
      SiteSetting.sysaru_app_home_slider_count.to_i.clamp(MIN_COUNT, MAX_COUNT)
    end
  end
end
