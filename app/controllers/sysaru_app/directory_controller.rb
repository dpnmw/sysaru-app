# frozen_string_literal: true

module SysaruApp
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
