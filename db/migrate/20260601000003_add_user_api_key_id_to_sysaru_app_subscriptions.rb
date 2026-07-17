# frozen_string_literal: true

class AddUserApiKeyIdToSysaruAppSubscriptions < ActiveRecord::Migration[7.0]
  TABLES = %i[sysaru_app_fcm_subscriptions sysaru_app_expo_subscriptions].freeze

  def up
    TABLES.each do |table|
      add_column table, :user_api_key_id, :integer unless column_exists?(table, :user_api_key_id)
      add_index table, :user_api_key_id, if_not_exists: true

      unless foreign_key_exists?(table, :user_api_keys, column: :user_api_key_id)
        add_foreign_key table, :user_api_keys, column: :user_api_key_id, on_delete: :cascade
      end
    end
  end

  def down
    TABLES.each do |table|
      if foreign_key_exists?(table, :user_api_keys, column: :user_api_key_id)
        remove_foreign_key table, :user_api_keys, column: :user_api_key_id
      end
      remove_column table, :user_api_key_id if column_exists?(table, :user_api_key_id)
    end
  end
end
