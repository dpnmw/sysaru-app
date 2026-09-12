# frozen_string_literal: true

module SysaruApp
  class AdminAuthenticationController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def status
      render json: {
               native_login: SiteSetting.sysaru_app_native_login_enabled,
               local_login: SiteSetting.enable_local_logins,
               google: SiteSetting.enable_google_oauth2_logins,
               facebook: SiteSetting.enable_facebook_logins,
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

    def update
      SiteSetting.sysaru_app_native_login_enabled =
        ActiveModel::Type::Boolean.new.cast(params[:native_login])
      render json: { native_login: SiteSetting.sysaru_app_native_login_enabled }
    end
  end
end
