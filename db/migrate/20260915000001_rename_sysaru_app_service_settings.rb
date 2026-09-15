# frozen_string_literal: true

# Carries the values of two renamed settings across, so a forum that changed
# either one keeps its value.
class RenameSysaruAppServiceSettings < ActiveRecord::Migration[7.0]
  RENAMES = {
    "sysaru_app_acmanager_url" => "sysaru_app_service_url",
    "sysaru_app_directory_worker_url" => "sysaru_app_directory_url",
  }.freeze

  def up
    RENAMES.each do |old_name, new_name|
      execute <<~SQL
        UPDATE site_settings
           SET name = '#{new_name}'
         WHERE name = '#{old_name}'
           AND NOT EXISTS (SELECT 1 FROM site_settings WHERE name = '#{new_name}')
      SQL
      execute "DELETE FROM site_settings WHERE name = '#{old_name}'"
    end
  end

  def down
    RENAMES.each do |old_name, new_name|
      execute <<~SQL
        UPDATE site_settings
           SET name = '#{old_name}'
         WHERE name = '#{new_name}'
           AND NOT EXISTS (SELECT 1 FROM site_settings WHERE name = '#{old_name}')
      SQL
    end
  end
end
