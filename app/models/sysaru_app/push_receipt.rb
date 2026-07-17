# frozen_string_literal: true

module SysaruApp
  class PushReceipt < ActiveRecord::Base
    self.table_name = "sysaru_app_push_notification_receipts"

    validates :receipt_id, presence: true, uniqueness: true
    validates :token, presence: true
  end
end
