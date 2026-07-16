# frozen_string_literal: true

module SysaruApp
  # PUBLIC directory-verify endpoint. The sysaru-connect Worker calls
  # GET /sysaru-app/directory/verify?token=… during an opt-in/opt-out to prove
  # the request originated from this forum. The Worker has no forum creds, so
  # this mirrors NativeAuthController's public-endpoint skips (same base class,
  # same before_action chain — the skips are known to be valid here). It only
  # echoes yes/no for a token the caller already supplied (no enumeration).
  class DirectoryVerifyController < ::SysaruApp::ApplicationController
    skip_before_action :ensure_logged_in, only: %i[verify]
    skip_before_action :verify_authenticity_token, only: %i[verify]
    skip_before_action :check_xhr, only: %i[verify]
    skip_before_action :redirect_to_login_if_required, only: %i[verify]

    def verify
      RateLimiter.new(nil, "sysaru-dir-verify-#{request.remote_ip}", 30, 1.minute).performed!

      action = SysaruApp::DirectoryLister.verify(params[:token])
      if action
        render json: { ok: true, action: action }
      else
        render json: { ok: false }, status: :not_found
      end
    rescue RateLimiter::LimitExceeded
      render json: { ok: false }, status: :too_many_requests
    end
  end
end
