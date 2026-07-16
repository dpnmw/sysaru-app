# frozen_string_literal: true

SysaruApp::Engine.routes.draw do
  # Public config API
  get "config" => "config#show"

  # Locales API
  get "locales" => "locales#index"
  get "locales/:locale" => "locales#show"

  # Public weekly-top-contributors story bar feed. One call returns the
  # leaderboard + each contributor's recent topics + extracted video metadata
  # (mp4/webm/youtube), replacing a client-side fan-out of ~60 requests.
  get "stories" => "stories#index"

  # Hot-filter summary card payload — count + window only. Fed from
  # TopicHotScore.hottest_topic_ids (the same set /hot.json uses), so it
  # stays consistent with the list the user is about to scroll.
  get "hot/summary" => "hot_summary#show"

  # Push notification token registration (requires authentication)
  post "push/subscribe"   => "push#subscribe"
  post "push/unsubscribe" => "push#unsubscribe"

  # Native auth — two-step flow that mirrors Discourse's browser approval:
  # 1. validate: full credential + 2FA check, returns a one-shot approval token
  #    (5-min TTL, stored in redis). No UserApiKey created yet.
  # 2. login:    redeems the approval token + explicit user_approved flag,
  #    mints the UserApiKey. No credentials, no 2FA — the token is the proof.
  # `auth_config` (not `config`) avoids shadowing ActionController::Base#config,
  # which causes infinite recursion in Rails' render instrumentation.
  get  "auth/config"          => "native_auth#auth_config"
  post "auth/validate"        => "native_auth#validate"
  post "auth/login"           => "native_auth#login"
  post "auth/forgot-password" => "native_auth#forgot_password"

  # Public directory-verify — the sysaru-connect Worker calls this during an
  # opt-in/opt-out to prove the request originated from this forum.
  get "directory/verify" => "directory_verify#verify"
end

Discourse::Application.routes.draw do
  scope "/admin/plugins/sysaru-app", constraints: AdminConstraint.new do
    # Admin page shells + file downloads (format: false)
    scope format: false do
      get "/sa-overview" => "sysaru_app/admin#index"
      get "/sa-authentication" => "sysaru_app/admin#index"
      get "/sa-connect" => "sysaru_app/admin#index"
      get "/sa-features" => "sysaru_app/admin#index"
      get "/sa-notifications" => "sysaru_app/admin#index"
      get "/sa-licensed" => "sysaru_app/admin#index"
      get "/sa-support" => "sysaru_app/admin#index"
    end

    # Admin JSON API
    scope format: :json do
      # Authentication tab — site-wide auth config snapshot
      get "/auth/status" => "sysaru_app/admin_authentication#status"

      # Features
      get "/features/flags" => "sysaru_app/admin_features#index"
      put "/features/flags" => "sysaru_app/admin_features#update"

      # Notifications
      get "/notifications/settings" => "sysaru_app/admin_notifications#settings"
      put "/notifications/settings" => "sysaru_app/admin_notifications#update_settings"
      post "/notifications/relay/activate" => "sysaru_app/admin_notifications#activate_relay"
      post "/notifications/relay/clear"    => "sysaru_app/admin_notifications#clear_relay"
      delete "/notifications/subscriptions/:id" => "sysaru_app/admin_notifications#remove_subscription"
      post   "/notifications/test"              => "sysaru_app/admin_notifications#test_push"
      get  "/notifications/search"  => "sysaru_app/admin_notifications#search"
      post "/notifications/cleanup" => "sysaru_app/admin_notifications#cleanup"

      # Connect tab — self-service directory listing
      get  "/directory/status" => "sysaru_app/directory#status"
      post "/directory/opt"    => "sysaru_app/directory#opt"

      # Licensed tab — per-forum admin-dashboard license, validated against
      # acmanager. Drives the app's opaque SysaruAppEngine flag. Server-side only.
      get  "/license/status"   => "sysaru_app/admin_license#status"
      post "/license/activate" => "sysaru_app/admin_license#activate"
      post "/license/check"    => "sysaru_app/admin_license#check"
      post "/license/reset"    => "sysaru_app/admin_license#reset"
    end
  end
end
