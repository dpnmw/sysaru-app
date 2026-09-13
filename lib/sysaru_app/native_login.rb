# frozen_string_literal: true

module ::SysaruApp
  # Whether the app may collect credentials itself, and why not when it may
  # not. Native login is the plugin's opt-in AND the forum having no other
  # way in: DiscourseConnect and social providers are configured on the
  # server and can only be completed in a browser, so a forum that has any of
  # them sends everyone to the browser flow, where those buttons live. Mixing
  # the two would show a password form to members who have no password.
  #
  # The app reads the result from /config; the endpoints enforce it too, so a
  # stale build cannot keep using native login after a provider is turned on.
  module NativeLogin
    APP_SCHEME_REDIRECT = "sysaru://auth_redirect"

    def self.setting_on?
      SiteSetting.sysaru_app_native_login_enabled
    end

    # Names of the login providers configured on the server, e.g.
    # google_oauth2, facebook, apple, github, twitter, discord, plus any a
    # plugin adds. DiscourseConnect is listed under its own name since it is a
    # site setting, not an auth provider.
    def self.external_providers
      names = []
      names << "discourse_connect" if SiteSetting.enable_discourse_connect
      begin
        names.concat(Discourse.enabled_auth_providers.map { |p| p.authenticator.name })
      rescue StandardError
        # An authenticator that raises while checking `enabled?` should not
        # take the login screen down with it; treat it as absent.
      end
      names.uniq
    end

    def self.blocked?
      external_providers.any?
    end

    def self.available?
      setting_on? && !blocked?
    end

    # Whether the forum lets a user API key redirect back to the app's own
    # scheme. The plugin whitelists it on boot, but a forum running an older
    # plugin build never did, and Discourse's own discourse:// entry is on
    # every site. The app picks its redirect scheme from this answer.
    def self.app_scheme_redirect_allowed?
      SiteSetting
        .allowed_user_api_auth_redirects
        .to_s
        .split("|")
        .any? { |u| u.strip == APP_SCHEME_REDIRECT }
    end
  end
end
