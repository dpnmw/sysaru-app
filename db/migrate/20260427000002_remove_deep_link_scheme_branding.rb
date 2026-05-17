# frozen_string_literal: true

class RemoveDeepLinkSchemeBranding < ActiveRecord::Migration[7.0]
  # Drops the `deep_link_scheme` branding row. The URL scheme is a build-time
  # property baked into AndroidManifest.xml / Info.plist by Expo from
  # `brand.json`'s top-level `scheme` field — it cannot be changed at runtime
  # by the OS. The plugin row was never read by the app and only created the
  # appearance of admin controllability where none exists; admins changing
  # the value would have either broken nothing (best case) or generated
  # outbound deep links the OS can't route (worst case).
  #
  # Safe to re-run: DELETE is idempotent. No data loss concern — the value
  # was never wired to any app behavior.
  def up
    execute <<~SQL
      DELETE FROM sysaru_app_configs
      WHERE brand_key = 'sysaru'
        AND config_type = 'branding'
        AND config_key = 'deep_link_scheme'
    SQL
  end

  def down
    now = Time.current
    execute <<~SQL
      INSERT INTO sysaru_app_configs (brand_key, config_type, config_key, config_value, position, enabled, created_at, updated_at)
      VALUES ('sysaru', 'branding', 'deep_link_scheme', 'sysaru', 11, true, '#{now}', '#{now}')
      ON CONFLICT DO NOTHING
    SQL
  end
end
