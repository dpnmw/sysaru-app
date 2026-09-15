# frozen_string_literal: true

# One subscriptions table with a provider neutral name, and the retired
# delivery path's tables removed. Nothing has written to those tables since
# delivery moved to the current sender.
class RenamePushSubscriptions < ActiveRecord::Migration[7.0]
  # Children first: the retries and receipts tables reference the notifications
  # table.
  RETIRED = %i[
    sysaru_app_push_notification_retries
    sysaru_app_push_notification_receipts
    sysaru_app_push_notifications
    sysaru_app_expo_subscriptions
  ].freeze

  def up
    if table_exists?(:sysaru_app_fcm_subscriptions) && !table_exists?(:sysaru_app_push_subscriptions)
      rename_table :sysaru_app_fcm_subscriptions, :sysaru_app_push_subscriptions
    end

    if column_exists?(:sysaru_app_push_subscriptions, :fcm_token)
      rename_column :sysaru_app_push_subscriptions, :fcm_token, :device_token
    end

    RETIRED.each { |t| drop_table(t, if_exists: true) }
  end

  def down
    if table_exists?(:sysaru_app_push_subscriptions) && !table_exists?(:sysaru_app_fcm_subscriptions)
      rename_table :sysaru_app_push_subscriptions, :sysaru_app_fcm_subscriptions
    end

    if column_exists?(:sysaru_app_fcm_subscriptions, :device_token)
      rename_column :sysaru_app_fcm_subscriptions, :device_token, :fcm_token
    end
  end
end
