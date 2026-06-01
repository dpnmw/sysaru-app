# frozen_string_literal: true

module SysaruApp
  class FcmSubscription < ActiveRecord::Base
    self.table_name = "sysaru_app_fcm_subscriptions"

    belongs_to :user
    belongs_to :user_auth_token, optional: true

    validates :fcm_token, presence: true, uniqueness: true
    validates :platform, presence: true, inclusion: { in: %w[ios android] }
    validates :application_name, presence: true
  end
end
