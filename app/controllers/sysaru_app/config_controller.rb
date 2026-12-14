# frozen_string_literal: true

module SysaruApp
  class ConfigController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    def show
      brand_key = params[:brand] || "sysaru"

      config = SysaruApp::ConfigBuilder.build(brand_key)
      version = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0
      # The deploy has to be part of the etag. config_version only moves when
      # an admin toggles a feature, so a rebuild that CHANGES what build()
      # returns — a new availability rule, a new field — kept the old etag,
      # every client revalidated into a 304, and the new payload never
      # reached them. git_version changes on every deploy, which is exactly
      # the signal that was missing.
      etag = "\"#{brand_key}-v#{version}-#{Discourse.git_version}\""

      if stale?(etag: etag, public: false)
        response.headers["Cache-Control"] = "private, max-age=0, must-revalidate"
        render json: config
      end
    end
  end
end
