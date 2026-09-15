# frozen_string_literal: true

# Renames the watch list table and its setting, which first shipped under an
# older feature name.
class RenameCinemaToWatchLists < ActiveRecord::Migration[7.0]
  def up
    if table_exists?(:sysaru_app_cinema_playlists) && !table_exists?(:sysaru_app_watch_lists)
      rename_table :sysaru_app_cinema_playlists, :sysaru_app_watch_lists
    end

    execute <<~SQL
      ALTER INDEX IF EXISTS idx_sysaru_app_cinema_playlists_user_brand
        RENAME TO idx_sysaru_app_watch_lists_user_brand
    SQL

    execute <<~SQL
      UPDATE site_settings
         SET name = 'sysaru_app_watch_list_sync_enabled'
       WHERE name = 'sysaru_app_cinema_sync_enabled'
         AND NOT EXISTS (
           SELECT 1 FROM site_settings WHERE name = 'sysaru_app_watch_list_sync_enabled'
         )
    SQL
    execute "DELETE FROM site_settings WHERE name = 'sysaru_app_cinema_sync_enabled'"
  end

  def down
    if table_exists?(:sysaru_app_watch_lists) && !table_exists?(:sysaru_app_cinema_playlists)
      rename_table :sysaru_app_watch_lists, :sysaru_app_cinema_playlists
    end

    execute <<~SQL
      ALTER INDEX IF EXISTS idx_sysaru_app_watch_lists_user_brand
        RENAME TO idx_sysaru_app_cinema_playlists_user_brand
    SQL

    execute <<~SQL
      UPDATE site_settings
         SET name = 'sysaru_app_cinema_sync_enabled'
       WHERE name = 'sysaru_app_watch_list_sync_enabled'
         AND NOT EXISTS (
           SELECT 1 FROM site_settings WHERE name = 'sysaru_app_cinema_sync_enabled'
         )
    SQL
  end
end
