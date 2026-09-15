# frozen_string_literal: true

# The plugin's whole schema in one place.
class SysaruAppCreateSchema < ActiveRecord::Migration[7.0]
  def up
    create_table :sysaru_app_push_subscriptions, if_not_exists: true do |t|
      t.integer :user_id, null: false
      t.string :device_token, null: false
      t.string :application_name, null: false
      t.string :platform, null: false
      t.string :brand_key, default: "sysaru"
      t.integer :user_auth_token_id
      t.integer :user_api_key_id
      t.timestamps
    end
    add_index :sysaru_app_push_subscriptions, :device_token, unique: true, if_not_exists: true
    add_index :sysaru_app_push_subscriptions, :user_api_key_id, if_not_exists: true
    add_fk :sysaru_app_push_subscriptions, :users, :user_id
    add_fk :sysaru_app_push_subscriptions, :user_auth_tokens, :user_auth_token_id
    add_fk :sysaru_app_push_subscriptions, :user_api_keys, :user_api_key_id, cascade: true

    # One watch list document per user per brand, with a revision so a second
    # device cannot overwrite a newer one.
    create_table :sysaru_app_watch_lists, if_not_exists: true do |t|
      t.integer :user_id, null: false
      t.string :brand_key, null: false, default: "sysaru"
      t.column :payload, :jsonb, null: false, default: {}
      t.integer :revision, null: false, default: 1
      t.string :device_id
      t.timestamps
    end
    add_index :sysaru_app_watch_lists,
              %i[user_id brand_key],
              unique: true,
              name: "idx_sysaru_app_watch_lists_user_brand",
              if_not_exists: true
    add_fk :sysaru_app_watch_lists, :users, :user_id

    # Per brand settings the admin tabs edit, and the app reads through /config.
    create_table :sysaru_app_configs, if_not_exists: true do |t|
      t.string :brand_key, null: false, default: "sysaru"
      t.string :config_type, null: false
      t.string :config_key, null: false
      t.text :config_value, null: false
      t.integer :position, default: 0
      t.boolean :enabled, default: true
      t.timestamps
    end
    add_index :sysaru_app_configs,
              %i[brand_key config_type config_key],
              unique: true,
              name: "idx_sysaru_app_configs_unique",
              if_not_exists: true

    create_table :sysaru_app_locale_files, if_not_exists: true do |t|
      t.string :brand_key, null: false, default: "sysaru"
      t.string :locale, null: false
      t.string :label, null: false
      t.integer :version, null: false, default: 1
      t.text :po_data, null: false
      t.timestamps
    end
    add_index :sysaru_app_locale_files, %i[brand_key locale], unique: true, if_not_exists: true

    # Daily totals behind the Analytics tab: a day, a metric name and a count.
    create_table :sysaru_app_daily_stats, if_not_exists: true do |t|
      t.date :date, null: false
      t.string :metric, null: false, limit: 64
      t.bigint :value, null: false, default: 0
    end
    add_index :sysaru_app_daily_stats,
              %i[date metric],
              unique: true,
              name: "idx_sysaru_app_daily_stats_date_metric",
              if_not_exists: true
    add_index :sysaru_app_daily_stats, :metric, name: "idx_sysaru_app_daily_stats_metric", if_not_exists: true
  end

  def down
    %i[
      sysaru_app_daily_stats
      sysaru_app_locale_files
      sysaru_app_configs
      sysaru_app_watch_lists
      sysaru_app_push_subscriptions
    ].each { |t| drop_table(t, if_exists: true) }
  end

  private

  def add_fk(table, target, column, cascade: false)
    return if foreign_key_exists?(table, target, column: column)
    if cascade
      add_foreign_key table, target, column: column, on_delete: :cascade
    else
      add_foreign_key table, target, column: column
    end
  end
end
