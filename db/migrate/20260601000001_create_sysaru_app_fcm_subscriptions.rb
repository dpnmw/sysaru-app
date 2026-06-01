# frozen_string_literal: true

# Parallel subscriptions table for the FCM provider. Mirrors
# sysaru_app_expo_subscriptions structure (token column is fcm_token; the
# Expo-only experience_id is omitted). Used when sysaru_app_push_provider is
# "fcm"; the Expo table is left intact and unused in that mode.
class CreateSysaruAppFcmSubscriptions < ActiveRecord::Migration[7.0]
  def up
    create_table :sysaru_app_fcm_subscriptions do |t|
      t.integer :user_id, null: false
      t.string :fcm_token, null: false
      t.string :application_name, null: false
      t.string :platform, null: false
      t.string :brand_key, default: "sysaru"
      t.integer :user_auth_token_id
      t.timestamps
    end

    add_index :sysaru_app_fcm_subscriptions, [:fcm_token], unique: true
    add_foreign_key :sysaru_app_fcm_subscriptions, :users, column: :user_id
    add_foreign_key :sysaru_app_fcm_subscriptions, :user_auth_tokens,
                    column: :user_auth_token_id, on_delete: :cascade
  end

  def down
    drop_table :sysaru_app_fcm_subscriptions
  end
end
