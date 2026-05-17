# frozen_string_literal: true

class RemoveColorDefaultStyleBranding < ActiveRecord::Migration[7.0]
  # Drops the `color_default_style` branding row. Color style is a per-user
  # preference (each user picks their palette via the Color Style screen in
  # the mobile app, backed by AsyncStorage) — surfacing it as an admin-set
  # default added no value because the app's user-level setting always wins.
  # Removing both the admin row and the brand.json mirror so neither code
  # path tempts a future contributor to wire it back in.
  #
  # Safe to re-run: DELETE is idempotent. No data loss concern — the value
  # was never read by the app.
  def up
    execute <<~SQL
      DELETE FROM sysaru_app_configs
      WHERE brand_key = 'sysaru'
        AND config_type = 'branding'
        AND config_key = 'color_default_style'
    SQL
  end

  def down
    now = Time.current
    execute <<~SQL
      INSERT INTO sysaru_app_configs (brand_key, config_type, config_key, config_value, position, enabled, created_at, updated_at)
      VALUES ('sysaru', 'branding', 'color_default_style', 'Royal', 2, true, '#{now}', '#{now}')
      ON CONFLICT DO NOTHING
    SQL
  end
end
