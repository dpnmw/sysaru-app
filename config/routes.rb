# frozen_string_literal: true

SysaruApp::Engine.routes.draw do
  # Public config API
  get "config" => "config#show"

  # Public mode/cache state — polled once per 24h by the mobile app to
  # cheaply learn whether to switch between dynamic/static or whether to
  # wipe its local caches. See state_controller.rb for the rationale.
  get "state" => "state#show"

  # Public license status — mobile app polls this to gate premium features.
  # Returns only { active, tier?, days_remaining? }.
  get "license/status" => "license#status"

  # Locales API
  get "locales" => "locales#index"
  get "locales/:locale" => "locales#show"

  # Public weekly-top-contributors story bar feed. One call returns the
  # leaderboard + each contributor's recent topics + extracted video metadata
  # (mp4/webm/youtube), replacing a client-side fan-out of ~60 requests.
  # Gated by ForumFeatures.available?("gamification") — returns empty if off.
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
end

Discourse::Application.routes.draw do
  scope "/admin/plugins/sysaru-app", constraints: AdminConstraint.new do
    # Admin page shells + file downloads (format: false)
    scope format: false do
      get "/sa-overview" => "sysaru_app/admin#index"
      get "/sa-mode" => "sysaru_app/admin#index"
      get "/sa-authentication" => "sysaru_app/admin#index"
      get "/sa-branding" => "sysaru_app/admin#index"
      get "/sa-drawer" => "sysaru_app/admin#index"
      get "/sa-features" => "sysaru_app/admin#index"
      get "/sa-notifications" => "sysaru_app/admin#index"
      get "/sa-language" => "sysaru_app/admin#index"
      get "/sa-premium" => "sysaru_app/admin#index"
      get "/language/export" => "sysaru_app/admin_language#export_defaults"
    end

    # Admin JSON API
    scope format: :json do
      # Mode tab — dynamic vs static plugin behavior + cache token rotation
      get  "/mode"                => "sysaru_app/admin_mode#index"
      put  "/mode"                => "sysaru_app/admin_mode#update"
      post "/mode/clear_cache"    => "sysaru_app/admin_mode#clear_cache"

      # Authentication tab — site-wide auth config snapshot
      get "/auth/status" => "sysaru_app/admin_authentication#status"

      # Configuration (branding, welcome, legal)
      get "/configs" => "sysaru_app/admin_configuration#index"
      post "/configs" => "sysaru_app/admin_configuration#create"
      put "/configs/bulk" => "sysaru_app/admin_configuration#bulk_update"
      put "/configs/:id" => "sysaru_app/admin_configuration#update"
      delete "/configs/:id" => "sysaru_app/admin_configuration#destroy"

      # Drawer
      get "/drawer/items" => "sysaru_app/admin_drawer#index"
      post "/drawer/items" => "sysaru_app/admin_drawer#create"
      put "/drawer/items/:id" => "sysaru_app/admin_drawer#update"
      delete "/drawer/items/:id" => "sysaru_app/admin_drawer#destroy"
      post "/drawer/reorder" => "sysaru_app/admin_drawer#reorder"

      # Features
      get "/features/flags" => "sysaru_app/admin_features#index"
      put "/features/flags" => "sysaru_app/admin_features#update"

      # Notifications
      get "/notifications/settings" => "sysaru_app/admin_notifications#settings"
      put "/notifications/settings" => "sysaru_app/admin_notifications#update_settings"
      delete "/notifications/subscriptions/:id" => "sysaru_app/admin_notifications#remove_subscription"
      post   "/notifications/test"              => "sysaru_app/admin_notifications#test_push"
      get  "/notifications/search"  => "sysaru_app/admin_notifications#search"
      post "/notifications/cleanup" => "sysaru_app/admin_notifications#cleanup"

      # Language
      get "/language/locales" => "sysaru_app/admin_language#index"
      post "/language/locales" => "sysaru_app/admin_language#upload"
      delete "/language/locales/:id" => "sysaru_app/admin_language#destroy"

      # Licensing
      get    "/license/status"    => "sysaru_app/admin_license#status"
      post   "/license/activate"  => "sysaru_app/admin_license#activate"
      post   "/license/check"     => "sysaru_app/admin_license#check"
      put    "/license/telemetry" => "sysaru_app/admin_license#update_telemetry"
      delete "/license"           => "sysaru_app/admin_license#reset"
    end
  end
end
