# frozen_string_literal: true

module SysaruApp
  class PushSubscription < ActiveRecord::Base
    self.table_name = "sysaru_app_push_subscriptions"

    belongs_to :user
    belongs_to :user_auth_token, optional: true
    belongs_to :user_api_key, optional: true

    validates :device_token, presence: true, uniqueness: true
    validates :platform, presence: true, inclusion: { in: %w[ios android macos] }
    validates :application_name, presence: true

    def self.prune_orphaned_by_user_api_key
      where.not(user_api_key_id: nil)
        .where("user_api_key_id NOT IN (SELECT id FROM user_api_keys WHERE revoked_at IS NULL)")
        .delete_all
    end
  end
end
