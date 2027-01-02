# frozen_string_literal: true

module SysaruApp
  class ConfigController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    def show
      brand_key = params[:brand] || "sysaru"

      config = SysaruApp::ConfigBuilder.build(brand_key, guardian)
      version = PluginStore.get("sysaru_app", "config_version:#{brand_key}") || 0
      # The deploy has to be part of the etag. config_version only moves when
      # an admin toggles a feature, so a rebuild that CHANGES what build()
      # returns — a new availability rule, a new field — kept the old etag,
      # every client revalidated into a 304, and the new payload never
      # reached them. git_version changes on every deploy, which is exactly
      # the signal that was missing.
      slider = config[:home_slider]
      slider_tag = slider ? Digest::SHA1.hexdigest(slider.to_json)[0, 10] : "none"
      related_tag = Digest::SHA1.hexdigest(config[:related_topics].to_json)[0, 10]
      membership_tag = config[:membership_profiles] ? "mp1" : "mp0"
      notice_tag = Digest::SHA1.hexdigest(config[:membership_notice_categories].to_json)[0, 10]
      voice_tag = config[:voice_rooms] ? "vr1" : "vr0"
      etag =
        "\"#{brand_key}-v#{version}-#{Discourse.git_version}-#{slider_tag}-#{related_tag}-#{membership_tag}-#{notice_tag}-#{voice_tag}\""

      if stale?(etag: etag, public: false)
        response.headers["Cache-Control"] = "private, max-age=0, must-revalidate"
        render json: config
      end
    end
  end
end
