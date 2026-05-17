# frozen_string_literal: true

module SysaruApp
  # Tiny "is anything different?" endpoint the mobile app polls at most once
  # per 24h. Returns just the two fields that decide whether to fetch the
  # full /config response and whether to wipe local caches:
  #
  #   { default_mode: "dynamic" | "static",
  #     clear_cache_token: "<opaque rotation token>" }
  #
  # Why a separate route from /config:
  #   - Static-mode customers should pay near-zero bytes for the daily check.
  #     /config returns the full branding/drawer/onboarding/etc payload,
  #     which is wasted bandwidth for an app that won't render any of it.
  #   - The 24h poll cadence is a stable contract — we want it cheap enough
  #     to never be a target for further optimization.
  class StateController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    def show
      response.headers["Cache-Control"] = "no-store"
      render json: {
        default_mode: SiteSetting.sysaru_app_default_mode,
        clear_cache_token: SiteSetting.sysaru_app_clear_cache_token,
      }
    end
  end
end
