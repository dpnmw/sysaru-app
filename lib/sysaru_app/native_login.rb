# frozen_string_literal: true

module ::SysaruApp
  # Native login needs the plugin's own switch AND a forum with no other way
  # in: DiscourseConnect and social providers are configured on the server and
  # can only be completed in a browser, so a forum with any of them keeps the
  # browser flow. The endpoints enforce this as well as /config reporting it.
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

    # Whether this plugin's scheme is in core's allowed redirects. It is added
    # on boot; core's own discourse:// entry is present on every site.
    def self.app_scheme_redirect_allowed?
      allowed_redirects.include?(APP_SCHEME_REDIRECT)
    end

    # The redirects this plugin requires in core's allowed list.
    def self.required_redirects
      ["#{Discourse.base_url}/auth_redirect", APP_SCHEME_REDIRECT]
    end

    # Adds whatever is missing to core's allowed_user_api_auth_redirects and
    # returns the entries it added. Runs on boot from plugin.rb and on demand
    # from the Auth tab's repair button, because boot alone leaves gaps: a
    # forum that picked up this build has to restart first, and an admin can
    # delete the entry in Login settings at any time.
    def self.ensure_auth_redirects!
      current = allowed_redirects
      missing = required_redirects - current
      return [] if missing.empty?

      SiteSetting.allowed_user_api_auth_redirects = (current + missing).join("|")
      Rails.logger.info("[SysaruApp] Registered auth redirects: #{missing.join(", ")}")
      missing
    end

    def self.allowed_redirects
      SiteSetting.allowed_user_api_auth_redirects.to_s.split("|").map(&:strip).reject(&:blank?)
    end
  end
end
