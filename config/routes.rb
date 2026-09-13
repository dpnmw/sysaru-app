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

  # Cinema+ playlist sync. Signed-in only, one document per user (see
  # CinemaController).
  get "cinema/playlists" => "cinema#show"
  put "cinema/playlists" => "cinema#update"
end

Discourse::Application.routes.draw do
  scope "/admin/plugins/sysaru-app", constraints: AdminConstraint.new do
    scope format: false do
      get "/sa-overview" => "sysaru_app/admin#index"
      get "/sa-authentication" => "sysaru_app/admin#index"
      get "/sa-connect" => "sysaru_app/admin#index"
      get "/sa-features" => "sysaru_app/admin#index"
      get "/sa-notifications" => "sysaru_app/admin#index"
      get "/sa-licensed" => "sysaru_app/admin#index"
      get "/sa-support" => "sysaru_app/admin#index"
    end

    scope format: :json do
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

      get  "/directory/status" => "sysaru_app/directory#status"
      post "/directory/opt"    => "sysaru_app/directory#opt"

      get  "/license/status"   => "sysaru_app/admin_license#status"
      post "/license/activate" => "sysaru_app/admin_license#activate"
      post "/license/check"    => "sysaru_app/admin_license#check"
      post "/license/reset"    => "sysaru_app/admin_license#reset"
      put  "/license/telemetry" => "sysaru_app/admin_license#update_telemetry"
    end
  end
end
