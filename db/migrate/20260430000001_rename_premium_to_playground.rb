# frozen_string_literal: true

class RenamePremiumToPlayground < ActiveRecord::Migration[7.0]
  # Renames the "Premium" drawer category back to "Playground" on live servers.
  #
  # Reverses 20260418000004 (Playground→Premium). The user-facing label was
  # always arbitrary; the licensing tier is still called "Premium" elsewhere
  # in the plugin (license_checker, sa-premium admin tab, "Upgrade to Premium"
  # button). Only the drawer category is renamed here.
  #
  # Drawer items store their category inside the JSON config_value text column
  # (e.g. {"title":"Audio Bar", ... ,"category":"Premium", ...}). The substring
  # "\"category\":\"Premium\"" is unambiguous across all drawer rows — it's the
  # exact serialized form our seed uses — so a string REPLACE is safe and
  # doesn't require JSONB parsing.
  def up
    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, '"category":"Premium"', '"category":"Playground"'),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_value LIKE '%"category":"Premium"%'
    SQL
  end

  def down
    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, '"category":"Playground"', '"category":"Premium"'),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_value LIKE '%"category":"Playground"%'
    SQL
  end
end
