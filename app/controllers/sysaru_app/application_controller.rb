# frozen_string_literal: true

module SysaruApp
  class ApplicationController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME

    before_action :ensure_logged_in
    before_action :ensure_enabled!

    private

    def ensure_enabled!
      unless SysaruApp.enabled?
        raise Discourse::InvalidAccess.new(I18n.t("sysaru_app.errors.not_enabled"))
      end
    end

    def guardian
      @guardian ||= Guardian.new(current_user)
    end
  end
end
