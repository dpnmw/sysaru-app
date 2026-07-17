# frozen_string_literal: true

module SysaruApp
  class ConfigController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    def show
      brand_key = params[:brand] || "sysaru"

      config = SysaruApp::ConfigBuilder.build(brand_key)
      version = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0
      etag = "\"#{brand_key}-v#{version}\""

      if stale?(etag: etag, public: false)
        response.headers["Cache-Control"] = "private, max-age=0, must-revalidate"
        render json: config
      end
    end
  end
end
