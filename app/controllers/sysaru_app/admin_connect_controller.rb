# frozen_string_literal: true

module SysaruApp
  class AdminConnectController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

    def status
      render json: {
        listed:      SysaruApp::DirectoryLister.listed?,
        last_action: SysaruApp::DirectoryLister.last_action,
        category:    SiteSetting.sysaru_app_directory_category,
        location:    SiteSetting.sysaru_app_directory_location,
        categories:  SysaruApp::DirectoryLister::CATEGORIES,
        locations:   SysaruApp::DirectoryLister::LOCATIONS,
      }
    end

    def opt
      persist_segments

      # "save" stores the placement segments only. A listed forum sends "add"
      # instead, which stores them and re-lists.
      if params[:action_type] == "save"
        render json: { status: "saved", listed: SysaruApp::DirectoryLister.listed? }
        return
      end

      result = SysaruApp::DirectoryLister.request(params[:action_type])
      if result["status"]
        render json: { status: result["status"], listed: result["status"] == "listed" }
      else
        render json: { error: result["error"] }, status: :unprocessable_entity
      end
    end

    private

    # Optional placement params. Validated against the fixed vocabularies so a
    # crafted request can't write arbitrary strings into site settings.
    def persist_segments
      category = params[:category].to_s.strip.downcase
      if category.present? && SysaruApp::DirectoryLister::CATEGORIES.include?(category)
        SiteSetting.sysaru_app_directory_category = category
      end
      location = params[:location].to_s.strip.downcase
      if location.present? && SysaruApp::DirectoryLister::LOCATIONS.include?(location)
        SiteSetting.sysaru_app_directory_location = location
      end
    end
  end
end
