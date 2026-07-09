# frozen_string_literal: true

module SysaruApp
  class ExpoSubscription < ActiveRecord::Base
    self.table_name = "sysaru_app_expo_subscriptions"

    belongs_to :user
    belongs_to :user_auth_token, optional: true
    belongs_to :user_api_key, optional: true

    validates :expo_pn_token, presence: true, uniqueness: true
    validates :platform, presence: true, inclusion: { in: %w[ios android macos] }
    validates :application_name, presence: true
    # experience_id is intentionally not validated for presence —
    # Expo SDK 54 apps may omit it; default is empty string in the DB.

    # Remove subscriptions whose anchoring user-api-key has been revoked or
    # deleted (the user pulled the app authorization). Rows with no anchor are
    # left alone — they self-heal on the next registration. Shared by the manual
    # admin cleanup and the daily SysaruPruneOrphanedSubscriptions job.
    def self.prune_orphaned_by_user_api_key
      where.not(user_api_key_id: nil)
        .where("user_api_key_id NOT IN (SELECT id FROM user_api_keys WHERE revoked_at IS NULL)")
        .delete_all
    end
  end
end
