# frozen_string_literal: true

module Jobs
  class SysaruPruneOrphanedSubscriptions < ::Jobs::Scheduled
    every 1.day

    def execute(_args)
      SysaruApp::FcmSubscription.prune_orphaned_by_user_api_key
      SysaruApp::ExpoSubscription.prune_orphaned_by_user_api_key
    end
  end
end
