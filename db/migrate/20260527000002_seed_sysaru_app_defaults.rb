# frozen_string_literal: true

class SeedSysaruAppDefaults < ActiveRecord::Migration[7.0]
  def up
    brand = "sysaru"
    now = Time.current

    # --- Feature Flags ---
    flags = [
      { config_key: "showPostParticipants", config_value: "false", position: 0 },
      { config_key: "storyLayout", config_value: "card", position: 1 },
    ]

    flags.each do |item|
      execute <<~SQL
        INSERT INTO sysaru_app_configs (brand_key, config_type, config_key, config_value, position, enabled, created_at, updated_at)
        VALUES ('#{brand}', 'feature_flags', '#{item[:config_key]}', '#{item[:config_value].gsub("'", "''")}', #{item[:position]}, true, '#{now}', '#{now}')
        ON CONFLICT DO NOTHING
      SQL
    end
  end

  def down
    execute "DELETE FROM sysaru_app_configs WHERE brand_key = 'sysaru'"
  end
end
