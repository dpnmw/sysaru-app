# frozen_string_literal: true

class CreateSysaruAppSchema < ActiveRecord::Migration[7.0]
  def up
    create_table :sysaru_app_expo_subscriptions do |t|
      t.integer :user_id, null: false
      t.string :expo_pn_token, null: false
      t.string :experience_id, null: false
      t.string :application_name, null: false
      t.string :platform, null: false
      t.string :brand_key, default: "sysaru"
      t.integer :user_auth_token_id
      t.timestamps
    end

    add_index :sysaru_app_expo_subscriptions, [:expo_pn_token], unique: true
    add_foreign_key :sysaru_app_expo_subscriptions, :users, column: :user_id
    add_foreign_key :sysaru_app_expo_subscriptions, :user_auth_tokens, column: :user_auth_token_id, on_delete: :cascade

    create_table :sysaru_app_push_notifications do |t|
      t.integer :user_id
      t.string :username
      t.string :topic_title
      t.text :excerpt
      t.string :notification_type
      t.string :post_url
      t.boolean :is_pm
      t.boolean :is_chat, default: false
      t.boolean :is_thread, default: false
      t.string :channel_name
      t.timestamps
    end

    add_foreign_key :sysaru_app_push_notifications, :users, column: :user_id

    create_table :sysaru_app_push_notification_retries do |t|
      t.string :token
      t.integer :push_notification_id
      t.integer :retry_count, default: 0
      t.integer :lock_version, default: 0, null: false
      t.timestamps
    end

    add_foreign_key :sysaru_app_push_notification_retries, :sysaru_app_push_notifications, column: :push_notification_id

    create_table :sysaru_app_push_notification_receipts do |t|
      t.integer :push_notification_id
      t.string :token
      t.string :receipt_id
      t.timestamps
    end

    add_index :sysaru_app_push_notification_receipts, [:receipt_id], unique: true
    add_foreign_key :sysaru_app_push_notification_receipts, :sysaru_app_push_notifications, column: :push_notification_id

    create_table :sysaru_app_configs do |t|
      t.string :brand_key, null: false, default: "sysaru"
      t.string :config_type, null: false
      t.string :config_key, null: false
      t.text :config_value, null: false
      t.integer :position, default: 0
      t.boolean :enabled, default: true
      t.timestamps
    end

    add_index :sysaru_app_configs, %i[brand_key config_type config_key], unique: true, name: "idx_sysaru_app_configs_unique"

    create_table :sysaru_app_locale_files do |t|
      t.string :brand_key, null: false, default: "sysaru"
      t.string :locale, null: false
      t.string :label, null: false
      t.integer :version, null: false, default: 1
      t.text :po_data, null: false
      t.timestamps
    end

    add_index :sysaru_app_locale_files, %i[brand_key locale], unique: true
  end

  def down
    drop_table :sysaru_app_locale_files
    drop_table :sysaru_app_configs
    drop_table :sysaru_app_push_notification_receipts
    drop_table :sysaru_app_push_notification_retries
    drop_table :sysaru_app_push_notifications
    drop_table :sysaru_app_expo_subscriptions
  end
end
