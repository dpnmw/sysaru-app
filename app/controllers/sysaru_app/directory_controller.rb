# frozen_string_literal: true

module SysaruApp
  # Two audiences in one controller:
  #   • admin actions (status/opt) — gated by ::Admin::AdminController
  #   • verify — PUBLIC, called by the sysaru-connect Worker (no forum creds),
  #     so it skips login/CSRF like native_auth's public endpoints. It only
  #     echoes yes/no for a token the caller already supplied (no enumeration).
  class DirectoryController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

    # Only the verify action is public; carve it out of the admin gate.
    skip_before_action :redirect_to_login_if_required, only: [:verify]
    skip_before_action :verify_authenticity_token, only: [:verify]
    skip_before_action :check_xhr, only: [:verify]
    skip_before_action :ensure_logged_in, only: [:verify]
    skip_before_action :ensure_admin, only: [:verify]

    def status
      render json: {
        listed:      SysaruApp::DirectoryLister.listed?,
        last_action: SysaruApp::DirectoryLister.last_action,
      }
    end

    def opt
      result = SysaruApp::DirectoryLister.request(params[:action_type])
      if result["status"]
        render json: { status: result["status"], listed: result["status"] == "listed" }
      else
        render json: { error: result["error"] }, status: :unprocessable_entity
      end
    end

    # Public: the Worker calls GET .../directory/verify?token=… during an opt
    # request. Rate-limited by IP. Returns {ok:true, action} on match, else 404.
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
