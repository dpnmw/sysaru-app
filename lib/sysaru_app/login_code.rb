# frozen_string_literal: true

module ::SysaruApp
  # The one place that decides whether email code login is usable on this
  # forum. Four switches have to agree:
  #
  #   1. the plugin's native login switch (the code tab lives on that screen),
  #   2. the plugin's own login code switch,
  #   3. core's `enable_local_logins_via_code` upcoming change, without which
  #      Jobs::SendEmailLoginCode returns before sending anything,
  #   4. core's local login settings: `enable_local_logins`,
  #      `enable_local_logins_via_email`, and DiscourseConnect off. This is what
  #      SessionController#ensure_login_code_allowed checks too.
  #
  # Every predicate fails closed on a core that predates the feature, so the
  # plugin keeps working on an older Discourse with the tab simply absent.
  module LoginCode
    CHANGE = :enable_local_logins_via_code

    # Core has the feature at all.
    def self.supported?
      return false unless defined?(::EmailLoginCode) && defined?(::UpcomingChanges)
      ::UpcomingChanges.exists?(CHANGE)
    rescue StandardError
      false
    end

    # Core would actually send a code to an anonymous requester. Passing nil as
    # the user mirrors core: a change enabled for specific groups only is off
    # for anyone not signed in, which is everyone on a login screen.
    def self.core_enabled?
      return false unless supported?
      return false unless ::UpcomingChanges.enabled_for_user?(CHANGE, nil)
      return false unless SiteSetting.enable_local_logins
      return false unless SiteSetting.enable_local_logins_via_email
      return false if SiteSetting.enable_discourse_connect
      true
    rescue StandardError
      false
    end

    def self.available?
      SysaruApp::NativeLogin.available? && SiteSetting.sysaru_app_login_code_enabled &&
        core_enabled? && !captcha_required?
    end

    # The bundled discourse-captcha plugin makes /session/login-code solve a
    # CAPTCHA before any code is emailed, so bots cannot use it to mail
    # arbitrary addresses. The native endpoints have no CAPTCHA step, so with
    # CAPTCHA on, code login is reported unavailable and stays on core's
    # login page, where the challenge runs. Same test
    # as the captcha plugin's SessionControllerPatch#captcha_enabled?.
    def self.captcha_required?
      return false unless SiteSetting.respond_to?(:discourse_captcha_enabled)
      return false unless SiteSetting.discourse_captcha_enabled
      SiteSetting.discourse_captcha_provider.to_s != "none"
    rescue StandardError
      true
    end

    # Same three settings EmailLoginCode::Request#deliverable? and
    # EmailLoginCode::Redeem#can_register_new_account consult.
    def self.registrations_open?
      SiteSetting.allow_new_registrations && !SiteSetting.invite_only &&
        !SiteSetting.require_invite_code
    end

    def self.signup_available?
      available? && SiteSetting.sysaru_app_login_code_signup_enabled && registrations_open?
    end
  end
end
