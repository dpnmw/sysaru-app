# frozen_string_literal: true

module SysaruApp
  class AdminAuthenticationController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    # GET /admin/plugins/sysaru-app/auth/status.json
    def status
      render json: {
               local_login: SiteSetting.enable_local_logins,
               google: SiteSetting.enable_google_oauth2_logins,
               facebook: SiteSetting.enable_facebook_logins,
               # Apple is plugin-supplied (discourse-apple-auth) — guard so we
               # don't 500 when the plugin isn't installed.
               apple:
                 SiteSetting.respond_to?(:sign_in_with_apple_enabled) &&
                   SiteSetting.sign_in_with_apple_enabled,
               github: SiteSetting.enable_github_logins,
               discourse_connect: SiteSetting.enable_discourse_connect,
               enforce_second_factor: SiteSetting.enforce_second_factor,
               user_api_key_allowed_groups: SiteSetting.user_api_key_allowed_groups,
               active_mobile_keys_count:
                 UserApiKey
                   .joins(:client)
                   .where(user_api_key_clients: { client_id: NativeAuthController::CLIENT_ID })
                   .where(revoked_at: nil)
                   .count,
             }
    end
  end
end
