# frozen_string_literal: true

module SysaruApp
  class AdminController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def index
    end
  end
end
