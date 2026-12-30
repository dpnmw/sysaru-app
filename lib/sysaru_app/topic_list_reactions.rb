# frozen_string_literal: true

module ::SysaruApp
  module TopicListReactions
    def self.enabled?
      SysaruApp.enabled? && SiteSetting.respond_to?(:discourse_reactions_enabled) &&
        SiteSetting.discourse_reactions_enabled
    end
  end
end
