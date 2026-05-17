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
        # Always revalidate so admin toggles propagate to the mobile app on the
        # next request. Etag-based 304s keep the round-trip cheap when nothing
        # changed; the mobile app keeps its own 30-min AsyncStorage cache to
        # avoid hammering the endpoint, so a "no HTTP cache" stance here is
        # the right pairing.
        response.headers["Cache-Control"] = "private, max-age=0, must-revalidate"
        render json: config
      end
    end
  end
end
