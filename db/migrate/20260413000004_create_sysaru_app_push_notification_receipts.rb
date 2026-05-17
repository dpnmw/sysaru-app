# frozen_string_literal: true

class CreateSysaruAppPushNotificationReceipts < ActiveRecord::Migration[7.0]
  def change
    create_table :sysaru_app_push_notification_receipts do |t|
      t.integer :push_notification_id
      t.string :token
      t.string :receipt_id
      t.timestamps
    end

    add_index :sysaru_app_push_notification_receipts, [:receipt_id], unique: true
    add_foreign_key :sysaru_app_push_notification_receipts, :sysaru_app_push_notifications, column: :push_notification_id
  end
end
