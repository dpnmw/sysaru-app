# frozen_string_literal: true

# The settings a new install starts with. Anything an admin has already saved
# is left alone.
class SysaruAppSeedDefaults < ActiveRecord::Migration[7.0]
  DEFAULTS = [
    { key: "showPostParticipants", value: "false", position: 0 },
    { key: "storyCount", value: "15", position: 1 },
  ].freeze

  def up
    now = Time.current
    DEFAULTS.each do |item|
      execute <<~SQL
        INSERT INTO sysaru_app_configs
          (brand_key, config_type, config_key, config_value, position, enabled, created_at, updated_at)
        VALUES
          ('sysaru', 'feature_flags', '#{item[:key]}', '#{item[:value]}', #{item[:position]}, true, '#{now}', '#{now}')
        ON CONFLICT DO NOTHING
      SQL
    end
  end

  def down
    keys = DEFAULTS.map { |i| "'#{i[:key]}'" }.join(", ")
    execute <<~SQL
      DELETE FROM sysaru_app_configs
       WHERE brand_key = 'sysaru' AND config_type = 'feature_flags' AND config_key IN (#{keys})
    SQL
  end
end
