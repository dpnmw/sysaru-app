# frozen_string_literal: true

module SysaruApp
  # Admin-only actions for the Connect tab (self-service directory listing).
  # Mirrors AdminNotificationsController: plain ::Admin::AdminController, no
  # before_action skips. The PUBLIC verify endpoint the Worker calls lives in
  # DirectoryVerifyController (a different base with the right skip chain).
  class DirectoryController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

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
  end
end
