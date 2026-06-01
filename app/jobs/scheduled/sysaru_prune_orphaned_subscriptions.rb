# frozen_string_literal: true

module Jobs
  # Daily hygiene: remove push subscriptions whose anchoring user-api-key has
  # been revoked or deleted — e.g. the user removed the app authorization from
  # the web without logging out in the app. That's a *soft* revoke (revoked_at
  # is set, the row isn't deleted), so the FK cascade never fires. App logout
  # already unsubscribes immediately; this closes the revoke-from-elsewhere gap.
  # Runs for both provider tables. Rows with no user-api-key anchor are left
  # alone (they self-heal on the next registration).
  class SysaruPruneOrphanedSubscriptions < ::Jobs::Scheduled
    every 1.day

    def execute(_args)
      SysaruApp::FcmSubscription.prune_orphaned_by_user_api_key
      SysaruApp::ExpoSubscription.prune_orphaned_by_user_api_key
    end
  end
end
