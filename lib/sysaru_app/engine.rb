# frozen_string_literal: true

module SysaruApp
  class Engine < ::Rails::Engine
    isolate_namespace SysaruApp
    engine_name PLUGIN_NAME
  end
end
