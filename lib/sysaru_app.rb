# frozen_string_literal: true

module ::SysaruApp
  PLUGIN_NAME = "sysaru-app"

  def self.table_name_prefix
    "sysaru_app_"
  end

  def self.enabled?
    SiteSetting.sysaru_app_enabled
  end
end

require_relative "sysaru_app/engine"
