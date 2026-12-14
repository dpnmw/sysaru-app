# frozen_string_literal: true

SysaruApp::Engine.routes.draw do
  get "config" => "config#show"

  get "locales" => "locales#index"
  get "locales/:locale" => "locales#show"

  get "stories" => "stories#index"

  get "hot/summary" => "hot_summary#show"

  post "push/subscribe"   => "push#subscribe"
  post "push/unsubscribe" => "push#unsubscribe"

  get  "auth/config"          => "native_auth#auth_config"
  post "auth/validate"        => "native_auth#validate"
  post "auth/login"           => "native_auth#login"
  post "auth/forgot-password" => "native_auth#forgot_password"
  # Email code login. Both end in the same approval token that auth/login
  # redeems, so the approval screen and key minting are shared with passwords.
  post "auth/code/request"    => "native_auth#code_request"
  post "auth/code/verify"     => "native_auth#code_verify"

  get "directory/verify" => "directory_verify#verify"

  # Watch list sync. Signed-in only, one document per user (see
  # WatchListsController). The cinema paths are the previous names, kept for
  # clients that still call them.
  get "watch/lists" => "watch_lists#show"
  put "watch/lists" => "watch_lists#update"
  get "cinema/playlists" => "watch_lists#show"
  put "cinema/playlists" => "watch_lists#update"
end

Discourse::Application.routes.draw do
  scope "/admin/plugins/sysaru-app", constraints: AdminConstraint.new do
    scope format: false do
      get "/sa-overview" => "sysaru_app/admin#index"
      get "/sa-analytics" => "sysaru_app/admin#index"
      get "/sa-authentication" => "sysaru_app/admin#index"
      get "/sa-connect" => "sysaru_app/admin#index"
      get "/sa-features" => "sysaru_app/admin#index"
      get "/sa-notifications" => "sysaru_app/admin#index"
      get "/sa-support" => "sysaru_app/admin#index"
    end

    scope format: :json do
      get "/analytics" => "sysaru_app/admin_analytics#show"

      get "/auth/status" => "sysaru_app/admin_authentication#status"
      put "/auth/settings" => "sysaru_app/admin_authentication#update"
      post "/auth/redirects/repair" => "sysaru_app/admin_authentication#repair_redirects"

      get "/features/flags" => "sysaru_app/admin_features#index"
      put "/features/flags" => "sysaru_app/admin_features#update"

      get "/notifications/settings" => "sysaru_app/admin_notifications#settings"
      put "/notifications/settings" => "sysaru_app/admin_notifications#update_settings"
      post "/notifications/relay/activate" => "sysaru_app/admin_notifications#activate_relay"
      post "/notifications/relay/clear"    => "sysaru_app/admin_notifications#clear_relay"
      post "/notifications/relay/recheck"  => "sysaru_app/admin_notifications#recheck_relay"
      post "/notifications/quota/refresh"  => "sysaru_app/admin_notifications#refresh_quota"
      delete "/notifications/subscriptions/:id" => "sysaru_app/admin_notifications#remove_subscription"
      post   "/notifications/test"              => "sysaru_app/admin_notifications#test_push"
      get  "/notifications/search"  => "sysaru_app/admin_notifications#search"
      post "/notifications/cleanup" => "sysaru_app/admin_notifications#cleanup"

      get  "/directory/status" => "sysaru_app/admin_connect#status"
      post "/directory/opt"    => "sysaru_app/admin_connect#opt"

      # Support tab: install report switch and installed version.
      get "/support/status"    => "sysaru_app/admin_support#status"
      put "/support/telemetry" => "sysaru_app/admin_support#update_telemetry"
      # The bundle an admin pastes into a support ticket, so a question can be
      # answered without anyone needing access to the forum.
      get "/support/diagnostics" => "sysaru_app/admin_support#diagnostics"
    end
  end
end
