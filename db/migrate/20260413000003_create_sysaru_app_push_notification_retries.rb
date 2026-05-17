# frozen_string_literal: true

class CreateSysaruAppPushNotificationRetries < ActiveRecord::Migration[7.0]
  def change
    create_table :sysaru_app_push_notification_retries do |t|
      t.string :token
      t.integer :push_notification_id
      t.integer :retry_count, default: 0
      t.integer :lock_version, default: 0, null: false
      t.timestamps
    end

    add_foreign_key :sysaru_app_push_notification_retries, :sysaru_app_push_notifications, column: :push_notification_id
  end
end
