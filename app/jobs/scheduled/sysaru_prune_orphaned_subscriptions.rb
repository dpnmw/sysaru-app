# frozen_string_literal: true

module Jobs
  class SysaruPruneOrphanedSubscriptions < ::Jobs::Scheduled
    every 1.day

    def execute(_args)
      removed = SysaruApp::FcmSubscription.prune_orphaned_by_user_api_key.to_i
      removed += SysaruApp::ExpoSubscription.prune_orphaned_by_user_api_key.to_i
      SysaruApp::DailyStat.increment!("push_tokens_removed", removed)
    end
  end
end
