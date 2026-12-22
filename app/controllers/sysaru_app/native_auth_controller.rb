# frozen_string_literal: true

module SysaruApp
  class NativeAuthController < SysaruApp::ApplicationController
    skip_before_action :ensure_logged_in,
                       only: %i[validate login auth_config forgot_password code_request code_verify]
    skip_before_action :verify_authenticity_token,
                       only: %i[validate login forgot_password code_request code_verify]
    skip_before_action :check_xhr,
                       only: %i[validate login auth_config forgot_password code_request code_verify]
    skip_before_action :redirect_to_login_if_required,
                       only: %i[validate login auth_config forgot_password code_request code_verify]

    # Native login is opt-in per forum. The gate lives here rather than only
    # in the app because /auth/validate and /auth/login are public and
    # unauthenticated: an older build, or anything else holding the URL, would
    # keep minting keys on a forum that had turned the feature off.
    # auth_config stays open, so a caller can read why the browser is needed.
    before_action :ensure_native_login_enabled,
                  only: %i[validate login forgot_password code_request code_verify]
    # The code endpoints additionally need the plugin's code switch AND core's
    # upcoming change, or the request would "succeed" and no email would go out.
    before_action :ensure_login_code_enabled, only: %i[code_request code_verify]
    # Same limits as core's SessionController puts in front of its own code
    # endpoints. They are before_actions there, so nothing inherits them here.
    before_action :rate_limit_code_request, only: :code_request
    before_action :rate_limit_code_verify, only: :code_verify

    CLIENT_ID         = "sysaru-app"
    APPLICATION_NAME  = "Sysaru Mobile App"
    DEFAULT_SCOPES    = %w[read write].freeze
    APPROVAL_TTL_SECS = 300
    APPROVAL_PREFIX   = "sa_approval_"
    MAX_KEYS_PER_MEMBER = 10
    # SessionController::FORGOT_PASSWORD_EMAIL_LIMIT_PER_DAY
    FORGOT_PASSWORD_PER_DAY = 6

    def validate
      params.require(:login)
      params.require(:password)

      return invalid_credentials if params[:password].to_s.length > User.max_password_length

      begin
        RateLimiter.new(
          nil,
          "login-hr-#{request.remote_ip}",
          SiteSetting.max_logins_per_ip_per_hour,
          1.hour,
        ).performed!
        RateLimiter.new(
          nil,
          "login-min-#{request.remote_ip}",
          SiteSetting.max_logins_per_ip_per_minute,
          1.minute,
        ).performed!
      rescue RateLimiter::LimitExceeded
        return render json: { error: "too_many_attempts" }, status: 429
      end

      throttle_key = params[:login].to_s.downcase[0, 100]
      begin
        RateLimiter
          .new(nil, "sa-native-login-user-#{throttle_key}", 10, 1.hour)
          .performed!
      rescue RateLimiter::LimitExceeded
        return render json: { error: "too_many_attempts" }, status: 429
      end

      user = User.find_by_username_or_email(params[:login].to_s.strip)

      # The per-account second factor limit is charged in second_factor_gate,
      # after the password is confirmed, as core's SessionController#create
      # does. Charging it here would reveal which accounts exist and let wrong
      # passwords lock the owner out of 2FA, since core shares the key.

      if user.blank? || !user.confirm_password?(params[:password].to_s)
        log_failed_login(user)
        return invalid_credentials
      end

      if user.password_expired?(params[:password].to_s)
        return render json: { error: "password_expired", fallback_to_browser: true }, status: 403
      end

      if user.suspended?
        return(
          render json: { error: "account_suspended", message: user.suspended_message },
                 status: 403
        )
      end

      if ScreenedIpAddress.should_block?(request.remote_ip)
        return render json: { error: "ip_blocked" }, status: 403
      end

      if !Rails.env.development? &&
           ScreenedIpAddress.block_admin_login?(user, request.remote_ip)
        return render json: { error: "admin_ip_blocked" }, status: 403
      end

      if SiteSetting.must_approve_users? && !user.approved?
        return render json: { error: "not_approved" }, status: 403
      end

      unless user.active && user.email_confirmed?
        return render json: { error: "not_activated" }, status: 403
      end

      unless user.staff? || user.in_any_groups?(SiteSetting.user_api_key_allowed_groups_map)
        return render json: { error: "insufficient_trust_level" }, status: 403
      end

      if second_factor_required?(user)
        if security_keys_only?(user)
          return(
            render json: { error: "security_key_required", fallback_to_browser: true },
                   status: 403
          )
        end

        if params[:second_factor_token].blank?
          return(
            render json: {
                     error: "two_factor_required",
                     methods: {
                       totp: user.totp_enabled?,
                       backup_codes: user.backup_codes_enabled?,
                       security_key: user.security_keys_enabled?,
                     },
                   },
                   status: 403
          )
        end

        result = verify_second_factor(user)

        unless result&.ok
          log_failed_login(user)
          return render json: { error: "invalid_2fa" }, status: 401
        end

        if SiteSetting.enforce_second_factor != "no" &&
             result.used_2fa_method == UserSecondFactor.methods[:backup_codes] &&
             user.security_keys_enabled?
          return(
            render json: { error: "security_key_required", fallback_to_browser: true },
                   status: 403
          )
        end
      elsif enforce_second_factor_for?(user)
        return(
          render json: {
                   error: "second_factor_enrollment_required",
                   fallback_to_browser: true,
                 },
                 status: 403
        )
      end

      render json: approval_payload(user)
    end

    def login
      params.require(:approval_token)

      unless params[:user_approved].to_s == "true"
        return render json: { error: "approval_required" }, status: 403
      end

      token = params[:approval_token].to_s
      return render json: { error: "invalid_token" }, status: 401 if token.blank?

      payload = parse_approval(Discourse.redis.getdel("#{APPROVAL_PREFIX}#{token}"))
      return render json: { error: "invalid_token" }, status: 401 if payload.nil?

      user = User.find_by(id: payload["user_id"])
      return render json: { error: "invalid_token" }, status: 401 if user.blank?

      # Core issues every app key under the user's credential lock and checks
      # the credential it came from again inside it (CurrentUser
      # #with_revalidated_credential), so a password reset that revokes
      # connected apps cannot race a key being minted. The approval token is
      # this flow's credential: it is bound to the password salt at validate
      # time, the way core binds a one time login token, so a reset in the
      # five minutes before approval voids it.
      key =
        with_credential_lock(user) do |locked|
          next :invalid unless approval_still_valid?(locked, payload)
          next :unavailable if locked.suspended? || !locked.active || !locked.email_confirmed?
          mint_user_api_key!(locked)
        end

      return render json: { error: "invalid_token" }, status: 401 if key == :invalid
      return render json: { error: "account_unavailable" }, status: 403 if key == :unavailable

      render json: {
               user_api_key: key.key,
               username: user.username,
               name: user.name,
               avatar_template: user.avatar_template_url,
               trust_level: user.trust_level,
             }
    end

    def auth_config
      render json: {
               native_login: SysaruApp::NativeLogin.available?,
               native_login_setting: SysaruApp::NativeLogin.setting_on?,
               external_providers: SysaruApp::NativeLogin.external_providers,
               app_scheme_redirect: SysaruApp::NativeLogin.app_scheme_redirect_allowed?,
               login_code: SysaruApp::LoginCode.available?,
               login_code_signup: SysaruApp::LoginCode.signup_available?,
               local_login: SiteSetting.enable_local_logins,
               google: SiteSetting.enable_google_oauth2_logins,
               facebook: SiteSetting.enable_facebook_logins,
               apple:
                 SiteSetting.respond_to?(:sign_in_with_apple_enabled) &&
                   SiteSetting.sign_in_with_apple_enabled,
               github: SiteSetting.enable_github_logins,
               twitter: SiteSetting.enable_twitter_logins,
               discourse_connect: SiteSetting.enable_discourse_connect,
               site_name: SiteSetting.title,
               allow_new_registrations: SiteSetting.allow_new_registrations,
               invite_only: SiteSetting.invite_only,
               must_approve_users: SiteSetting.must_approve_users,
             }
    end

    def forgot_password
      login = params[:login].to_s.strip
      return render json: { error: "login_required" }, status: 400 if login.blank?

      # Core's SessionController#forgot_password charges a per-login daily
      # limit before looking the account up, then a per-account one. The keys
      # are core's own, so this endpoint and core's share one budget and
      # neither can be used to get around the other.
      normalized = User.normalize_username(login.delete_prefix("@").strip)[0..100]
      begin
        RateLimiter
          .new(nil, "sa-forgot-password-#{request.remote_ip}", 6, 1.hour)
          .performed!
        RateLimiter
          .new(nil, "forgot-password-param-day-#{normalized}", FORGOT_PASSWORD_PER_DAY, 1.day)
          .performed!
      rescue RateLimiter::LimitExceeded
        return render json: { error: "too_many_attempts" }, status: 429
      end

      user = User.find_by_username_or_email(login)
      if user && user.active? && !user.staged? && forgot_password_account_allowed?(user)
        email_token =
          user.email_tokens.create!(
            email: user.email,
            scope: EmailToken.scopes[:password_reset],
          )
        Jobs.enqueue(
          :critical_user_email,
          type: "forgot_password",
          user_id: user.id,
          email_token: email_token.token,
        )
      end

      render json: { success: true }
    end

    # Email code login, step 1: send a six digit code to an address. Wraps
    # core's EmailLoginCode::Request, which owns the code itself (hashed with
    # the server secret, 10 minutes, 5 attempts, single use) and the mailer.
    #
    # The response is the same success whether or not the address has an
    # account, as in core, so the endpoint cannot be used to find out who is a
    # member. Core's service sends a code to ANY address it could later turn
    # into an account and never consults a signup switch, so the plugin's
    # switch is enforced here: with it off, an unknown address gets the same
    # success and no email.
    def code_request
      email = params[:email].to_s.strip.downcase
      return render json: { error: "invalid_email" }, status: 400 if email.blank?

      user = find_user_for_code(email)
      return render json: { success: true } if user.nil? && !SysaruApp::LoginCode.signup_available?

      EmailLoginCode::Request.call(
        params: { email: email, signup: user.nil? },
        ip_address: request.remote_ip,
      ) do
        on_success { render json: { success: true } }
        on_failed_policy(:can_register_from_ip) do
          render json: { error: "ip_blocked" }, status: 403
        end
        on_failed_contract { render json: { error: "invalid_email" }, status: 400 }
        on_failure { render json: { success: true } }
      end
    end

    # Email code login, step 2: check the code, then either log an existing
    # account in or create one, and hand back the same approval token that
    # /auth/validate does so /auth/login and the approval screen are shared.
    #
    # Two round trips are possible before the code is consumed: a second
    # factor (`two_factor_required`) and a missing full name (`name_required`).
    # Core's Verify refunds the attempt it burned on a match, so re-sending the
    # same code with the extra field is what core's own UI does too.
    def code_verify
      email = params[:email].to_s.strip.downcase
      code = params[:login_code].to_s.strip

      EmailLoginCode::Verify.call(params: { email: email, code: code }) do
        on_success { |user:| process_verified_code(email, code, user) }
        on_failed_contract { render json: { error: "invalid_code" }, status: 401 }
        on_failure { render json: { error: "invalid_code" }, status: 401 }
      end
    end

    private

    # fallback_to_browser marks an error that has to finish in the browser.
    def ensure_native_login_enabled
      return if SysaruApp::NativeLogin.available?

      render json: { error: "native_login_disabled", fallback_to_browser: true }, status: 403
    end

    def invalid_credentials
      render json: { error: "invalid_credentials" }, status: 401
    end

    # Discourse has no :failed_log_in UserHistory action. Core does not record
    # failed logins that way at all, it leans on the rate limiters. Asking for a
    # key that does not exist left `action` nil, so create! raised
    # RecordInvalid, which core renders as 422 — and every wrong password
    # answered "something went wrong, please try again" instead of "invalid
    # username or password". Write the row only if the action resolves, so this
    # starts working by itself if core ever grows one.
    def log_failed_login(user)
      return unless user
      action = UserHistory.actions[:failed_log_in]
      return if action.blank?
      UserHistory.create!(
        action: action,
        target_user_id: user.id,
        ip_address: request.remote_ip,
      )
    end

    # Core's SessionController#create asks for a second factor when the
    # account has TOTP, security keys OR backup codes. Backup codes outlive a
    # removed authenticator, so checking only TOTP and keys let such an
    # account in with the password alone.
    def second_factor_required?(user)
      if user.respond_to?(:requires_second_factor_for_login?)
        return user.requires_second_factor_for_login?
      end
      user.totp_enabled? || user.security_keys_enabled? || user.backup_codes_enabled?
    end

    def security_keys_only?(user)
      user.security_keys_enabled? && !user.totp_enabled?
    end

    def enforce_second_factor_for?(user)
      return false if SiteSetting.enforce_second_factor == "no"
      return true if SiteSetting.enforce_second_factor == "all"
      SiteSetting.enforce_second_factor == "staff" && user.staff?
    end

    def requested_scopes
      raw =
        params[:scopes].is_a?(Array) ? params[:scopes] : params[:scopes].to_s.split(",")
      raw = DEFAULT_SCOPES if raw.blank?
      requested = Set.new(raw.map(&:to_s).map(&:strip).reject(&:empty?))

      unless UserApiKey.allowed_scopes.superset?(requested)
        raise Discourse::InvalidAccess
      end

      requested.to_a
    end

    def verify_second_factor(user)
      explicit_method = params[:second_factor_method].presence&.to_i
      methods_to_try =
        if explicit_method
          [explicit_method]
        else
          [
            (UserSecondFactor.methods[:totp] if user.totp_enabled?),
            (UserSecondFactor.methods[:backup_codes] if user.backup_codes_enabled?),
          ].compact
        end

      result = nil
      methods_to_try.each do |method|
        sf_params =
          ActionController::Parameters.new(
            second_factor_token: params[:second_factor_token].to_s,
            second_factor_method: method,
          )
        result = user.authenticate_second_factor(sf_params, {})
        return result if result.ok
      end
      result
    end

    # The per-account cap. Over it, no email goes out but the answer stays the
    # same success, so the endpoint never reveals which logins have accounts.
    def forgot_password_account_allowed?(user)
      RateLimiter.new(
        nil,
        "forgot-password-login-day-#{user.username}",
        FORGOT_PASSWORD_PER_DAY,
        1.day,
      ).performed!(raise_error: false) != false
    end

    def ensure_login_code_enabled
      return if SysaruApp::LoginCode.available?

      render json: { error: "login_code_disabled", fallback_to_browser: true }, status: 403
    end

    # Mirrors SessionController#rate_limit_login_code_request: per IP, then per
    # address so one inbox cannot be flooded from many IPs.
    def rate_limit_code_request
      RateLimiter.new(nil, "login-code-hour-#{request.remote_ip}", 30, 1.hour).performed!
      RateLimiter.new(nil, "login-code-min-#{request.remote_ip}", 6, 1.minute).performed!

      email = params[:email].to_s.strip.downcase
      if email.present?
        RateLimiter.new(
          nil,
          "login-code-email-#{Digest::SHA256.hexdigest(email)}",
          3,
          1.hour,
        ).performed!
      end
    rescue RateLimiter::LimitExceeded
      render json: { error: "too_many_attempts" }, status: 429
    end

    # Mirrors SessionController#rate_limit_login_code_verify. The code's own
    # five attempt cap is the real guard; this keeps a scripted guesser from
    # burning codes for many addresses.
    def rate_limit_code_verify
      RateLimiter.new(nil, "login-code-verify-hour-#{request.remote_ip}", 30, 1.hour).performed!
      RateLimiter.new(nil, "login-code-verify-min-#{request.remote_ip}", 6, 1.minute).performed!
    rescue RateLimiter::LimitExceeded
      render json: { error: "too_many_attempts" }, status: 429
    end

    # Exact match only, the same lookup core's Request and Verify services use.
    def find_user_for_code(email)
      User.real.where(staged: false).with_email(email).first
    end

    # The code has matched. `user` is the existing account, or nil for an
    # address the forum has never seen.
    def process_verified_code(email, code, user)
      # A code for an unknown address can only have been sent while signup was
      # on. If it was turned off in the meantime, the code must not create an
      # account. Same generic answer as a wrong code so nothing is leaked.
      if user.nil? && !SysaruApp::LoginCode.signup_available?
        return render json: { error: "invalid_code" }, status: 401
      end

      if user
        # Everything /auth/validate checks except activation: the code proves
        # the inbox, so core's Redeem activates an unactivated account rather
        # than turning it away, and so does this.
        if (gate = account_gate_error(user, require_activation: false))
          return render json: gate[:json], status: gate[:status]
        end
        if (gate = second_factor_gate(user))
          return render json: gate[:json], status: gate[:status]
        end
      else
        # Required custom signup fields keep that forum's signup in the
        # browser. A required full name is one extra step, as core's UI does.
        if UserField.required.where(show_on_signup: true).exists?
          return(
            render json: { error: "signup_fields_required", fallback_to_browser: true },
                   status: 403
          )
        end
        if Site.full_name_required_for_signup && params[:name].to_s.strip.blank?
          return render json: { name_required: true }
        end
      end

      # Redeem consumes the code atomically (two devices cannot both win) and
      # creates the account when there is none, with a random username the way
      # core's passwordless signup does. Nothing before this point spends it.
      EmailLoginCode::Redeem.call(
        params: {
          email: email,
          code: code,
          name: params[:name].to_s,
          username: user ? nil : generated_code_username(email),
          user_fields: {},
        },
        ip_address: request.remote_ip,
      ) do
        on_success do |user:, existing_user:|
          finish_code_login(user, created_account: existing_user.nil?)
        end
        on_failed_policy(:can_register_new_account) do
          render json: { error: "registrations_closed" }, status: 403
        end
        on_failed_policy(:required_fields_provided) do
          render json: { error: "signup_fields_required", fallback_to_browser: true }, status: 403
        end
        on_failed_policy(:required_full_name_provided) { render json: { name_required: true } }
        on_model_errors(:user) { |invalid| render json: code_account_error(invalid), status: 403 }
        on_failed_contract { render json: { error: "invalid_code" }, status: 401 }
        on_failure { render json: { error: "invalid_code" }, status: 401 }
      end
    end

    # After Redeem: the account exists and is active. What is left is what the
    # forum lets it do, checked in the same order /auth/validate uses.
    def generated_code_username(email)
      5.times do
        username = RandomUsernameGenerator.generate(allow_when_disabled: true)
        return username if username.present? && User.username_available?(username, email)
      end
      nil
    end

    def finish_code_login(user, created_account:)
      if SiteSetting.must_approve_users? && !user.approved?
        return render json: { error: "not_approved", account_created: created_account }, status: 403
      end
      if (gate = account_gate_error(user, require_activation: true))
        return render json: gate[:json], status: gate[:status]
      end
      # A brand new account has no second factor to check, but a forum that
      # enforces one still needs it enrolled, which only the browser can do.
      if created_account && enforce_second_factor_for?(user)
        return(
          render json: {
                   error: "second_factor_enrollment_required",
                   fallback_to_browser: true,
                   account_created: true,
                 },
                 status: 403
        )
      end

      user.update_timezone_if_missing(params[:timezone]) if params[:timezone].present?

      render json: approval_payload(user).merge(account_created: created_account)
    end

    # The account level checks /auth/validate runs, as {json:, status:} or nil,
    # so the code flow can run them at two points (before the code is spent
    # and after the account exists) without repeating the list.
    def account_gate_error(user, require_activation:)
      if user.suspended?
        return(
          { json: { error: "account_suspended", message: user.suspended_message }, status: 403 }
        )
      end
      if ScreenedIpAddress.should_block?(request.remote_ip)
        return { json: { error: "ip_blocked" }, status: 403 }
      end
      if !Rails.env.development? &&
           ScreenedIpAddress.block_admin_login?(user, request.remote_ip)
        return { json: { error: "admin_ip_blocked" }, status: 403 }
      end
      if SiteSetting.must_approve_users? && !user.approved?
        return { json: { error: "not_approved" }, status: 403 }
      end
      if require_activation && !(user.active && user.email_confirmed?)
        return { json: { error: "not_activated" }, status: 403 }
      end
      unless user.staff? || user.in_any_groups?(SiteSetting.user_api_key_allowed_groups_map)
        return { json: { error: "insufficient_trust_level" }, status: 403 }
      end
      nil
    end

    # The second factor block of /auth/validate, for an existing account
    # signing in with a code. A code proves the inbox, not the second factor,
    # so TOTP and backup codes are still required; security keys still need
    # the browser.
    def second_factor_gate(user)
      if second_factor_required?(user)
        if security_keys_only?(user)
          return(
            { json: { error: "security_key_required", fallback_to_browser: true }, status: 403 }
          )
        end

        if params[:second_factor_token].blank?
          return(
            {
              json: {
                error: "two_factor_required",
                methods: {
                  totp: user.totp_enabled?,
                  backup_codes: user.backup_codes_enabled?,
                  security_key: user.security_keys_enabled?,
                },
              },
              status: 403,
            }
          )
        end

        begin
          RateLimiter.new(nil, "second-factor-min-#{user.username}", 6, 1.minute).performed!
        rescue RateLimiter::LimitExceeded
          return { json: { error: "too_many_attempts" }, status: 429 }
        end

        result = verify_second_factor(user)
        unless result&.ok
          log_failed_login(user)
          return { json: { error: "invalid_2fa" }, status: 401 }
        end

        if SiteSetting.enforce_second_factor != "no" &&
             result.used_2fa_method == UserSecondFactor.methods[:backup_codes] &&
             user.security_keys_enabled?
          return(
            { json: { error: "security_key_required", fallback_to_browser: true }, status: 403 }
          )
        end
      elsif enforce_second_factor_for?(user)
        return(
          {
            json: { error: "second_factor_enrollment_required", fallback_to_browser: true },
            status: 403,
          }
        )
      end
      nil
    end

    # Redeem could not save the new account. The only reason worth telling the
    # user apart from "try again" is the per IP registration cap, which core
    # surfaces the same way in SessionController#login_code_account_error.
    def code_account_error(user)
      ip_error =
        user.errors.find do |error|
          error.attribute == :ip_address &&
            error.type.in?(%i[blocked max_new_accounts_per_registration_ip])
        end
      ip_error ? { error: "ip_blocked", message: ip_error.message } : { error: "account_error" }
    end

    # Five minute, single use handle the approval screen trades for a key via
    # /auth/login. Shared by the password and code flows so both end the same
    # way.
    def approval_payload(user)
      approval_token = SecureRandom.urlsafe_base64(32)
      Discourse.redis.setex(
        "#{APPROVAL_PREFIX}#{approval_token}",
        APPROVAL_TTL_SECS,
        { user_id: user.id, password_salt: password_salt(user) }.to_json,
      )

      {
        valid: true,
        approval_token: approval_token,
        username: user.username,
        name: user.name,
        avatar_template: user.avatar_template_url,
        methods: {
          totp: user.totp_enabled?,
          backup_codes: user.backup_codes_enabled?,
        },
      }
    end

    # A token stored before the salt was added is a bare user id. Those
    # expire within APPROVAL_TTL_SECS, so they are simply refused.
    def parse_approval(raw)
      return nil if raw.blank?
      payload = JSON.parse(raw)
      payload.is_a?(Hash) && payload["user_id"].is_a?(Integer) ? payload : nil
    rescue JSON::ParserError
      nil
    end

    # Changing or removing the password replaces the salt; a code login
    # account without a password binds to nil, as core's
    # User#one_time_password_payload does.
    def password_salt(user)
      user.respond_to?(:user_password) ? user.user_password&.password_salt : nil
    end

    def approval_still_valid?(user, payload)
      payload["user_id"] == user.id && payload["password_salt"] == password_salt(user)
    end

    # User#with_credential_lock is the lock core's password change revokes
    # under. An older core has no revocation to race, so a row lock is enough.
    def with_credential_lock(user)
      if user.respond_to?(:with_credential_lock)
        user.with_credential_lock do |identity|
          next :invalid unless identity&.id == user.id
          yield User.uncached { User.find(user.id) }
        end
      else
        User.transaction { yield user.lock! }
      end
    end

    def mint_user_api_key!(user)
      scopes = requested_scopes

      client = UserApiKeyClient.find_or_initialize_by(client_id: CLIENT_ID)
      client.application_name = APPLICATION_NAME if client.application_name.blank?
      client.save! if client.new_record? || client.changed?

      new_key =
        client.keys.create!(
          user_id: user.id,
          scopes: scopes.map { |name| UserApiKeyScope.new(name: name) },
        )

      remove_surplus_keys!(client, user, new_key)

      new_key
    end

    def remove_surplus_keys!(client, user, new_key)
      own_keys = client.keys.where(user_id: user.id)

      own_keys.where.not(revoked_at: nil).destroy_all

      surplus_ids =
        own_keys
          .where(revoked_at: nil)
          .where.not(id: new_key.id)
          .order(last_used_at: :desc, id: :desc)
          .offset(MAX_KEYS_PER_MEMBER - 1)
          .pluck(:id)

      own_keys.where(id: surplus_ids).destroy_all if surplus_ids.present?
    end
  end
end
