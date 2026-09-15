# frozen_string_literal: true

module SysaruApp
  # Backs the Analytics tab. Aggregate counts only; nothing returned here
  # identifies a member.
  class AdminAnalyticsController < ::Admin::AdminController
    requires_plugin SysaruApp::PLUGIN_NAME

    def show
      render json: SysaruApp::AnalyticsReport.new(params[:days]).call
    end
  end
end
