# frozen_string_literal: true

module SysaruApp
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
