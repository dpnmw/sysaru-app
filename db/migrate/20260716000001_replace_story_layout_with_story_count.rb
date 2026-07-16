# frozen_string_literal: true

# Story layout (card/avatar) is now a per-user app preference on the Story
# screen. The plugin's storyLayout flag is dropped and replaced with storyCount
# (15/30/50), which drives how many contributor stories StoriesBuilder returns.
class ReplaceStoryLayoutWithStoryCount < ActiveRecord::Migration[7.0]
  def up
    execute <<~SQL
      DELETE FROM sysaru_app_configs
      WHERE config_type = 'feature_flags' AND config_key = 'storyLayout'
    SQL

    now = Time.current
    execute <<~SQL
      INSERT INTO sysaru_app_configs (brand_key, config_type, config_key, config_value, position, enabled, created_at, updated_at)
      VALUES ('sysaru', 'feature_flags', 'storyCount', '15', 1, true, '#{now}', '#{now}')
      ON CONFLICT DO NOTHING
    SQL
  end

  def down
    execute <<~SQL
      DELETE FROM sysaru_app_configs
      WHERE config_type = 'feature_flags' AND config_key = 'storyCount'
    SQL
  end
end
