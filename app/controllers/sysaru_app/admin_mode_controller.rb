# frozen_string_literal: true

require "securerandom"

module SysaruApp
  # Admin controller for the Mode tab. Two responsibilities:
  #
  #   1. Read/write `sysaru_app_default_mode` (dynamic | static)
  #   2. Rotate `sysaru_app_clear_cache_token` so the next time devices
  #      hit /state, they observe a token mismatch and wipe local caches.
  #
  # No license gating — mode is a deployment posture, not a paid feature.
  # An admin in static mode losing their license should not be silently
  # flipped back to dynamic; that would defeat the point of static mode.
  class AdminModeController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def index
      render json: {
        default_mode: SiteSetting.sysaru_app_default_mode,
        clear_cache_token: SiteSetting.sysaru_app_clear_cache_token,
      }
    end

    def update
      if params.key?(:default_mode)
        val = params[:default_mode].to_s
        # Reject anything outside the enum — Discourse would raise but the
        # admin UI shouldn't be able to send a bad value in the first place.
        if %w[dynamic static].include?(val)
          SiteSetting.sysaru_app_default_mode = val
        end
      end

      render json: {
        default_mode: SiteSetting.sysaru_app_default_mode,
        clear_cache_token: SiteSetting.sysaru_app_clear_cache_token,
      }
    end

    # Generates a fresh token. Apps observe the change on their next /state
    # poll (within 24h). Returns the new token so the UI can confirm the
    # action took effect.
    def clear_cache
      SiteSetting.sysaru_app_clear_cache_token = SecureRandom.hex(8)
      render json: {
        default_mode: SiteSetting.sysaru_app_default_mode,
        clear_cache_token: SiteSetting.sysaru_app_clear_cache_token,
      }
    end
  end
end
