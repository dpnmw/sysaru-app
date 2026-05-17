# frozen_string_literal: true

module SysaruApp
  class NativeAuthController < SysaruApp::ApplicationController
    # The parent (SysaruApp::ApplicationController) requires_login + ensure_enabled.
    # validate / login / auth_config / forgot_password are all stateless and
    # unauthenticated.
    skip_before_action :ensure_logged_in,
                       only: %i[validate login auth_config forgot_password]
    skip_before_action :verify_authenticity_token,
                       only: %i[validate login forgot_password]
    skip_before_action :check_xhr,
                       only: %i[validate login auth_config forgot_password]
    skip_before_action :redirect_to_login_if_required,
                       only: %i[validate login auth_config forgot_password]

    CLIENT_ID         = "sysaru-app"
    APPLICATION_NAME  = "Sysaru Mobile App"
    DEFAULT_SCOPES    = %w[read write].freeze
    APPROVAL_TTL_SECS = 300 # 5 minutes — matches the typical browser approval window
    APPROVAL_PREFIX   = "sa_approval_"

    # POST /sysaru-app/auth/validate
    # Full credential + 2FA check. Mirrors Discourse's session create flow.
    # On success, mints a one-shot approval token (redis, 5-min TTL) and returns
    # it to the app along with a profile preview to display on the approval screen.
    # The UserApiKey is *not* created here — that happens in #login after the
    # user explicitly approves access.
    def validate
      params.require(:login)
      params.require(:password)

      # Cheap guard against oversized password payloads (DoS / hash cost).
      return invalid_credentials if params[:password].to_s.length > User.max_password_length

      # IP throttle — honors the same site settings the core login flow uses,
      # so admins can tune via existing knobs.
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

      # Plugin-specific per-username throttle — defends a single account against
      # distributed brute-force across many IPs. Clamp the key to bound redis
      # namespace growth from malformed input.
      throttle_key = params[:login].to_s.downcase[0, 100]
      begin
        RateLimiter
          .new(nil, "sa-native-login-user-#{throttle_key}", 10, 1.hour)
          .performed!
      rescue RateLimiter::LimitExceeded
        return render json: { error: "too_many_attempts" }, status: 429
      end

      user = User.find_by_username_or_email(params[:login].to_s.strip)

      # Per-user 2FA throttle — rate-limits before we touch the password so
      # guesses against 2FA cost the same.
      RateLimiter.new(nil, "second-factor-min-#{user&.username}", 6, 1.minute).performed! if user

      if user.blank? || !user.confirm_password?(params[:password].to_s)
        log_failed_login(user)
        return invalid_credentials
      end

      # Password reset is a stateful flow that needs the browser. Tell the app.
      if user.password_expired?(params[:password].to_s)
        return render json: { error: "password_expired", fallback_to_browser: true }, status: 403
      end

      # Suspended / silenced / IP-blocked accounts — same gates the browser flow uses.
      if user.suspended?
        return(
          render json: { error: "account_suspended", message: user.suspended_message },
                 status: 403
        )
      end

      if ScreenedIpAddress.should_block?(request.remote_ip)
        return render json: { error: "ip_blocked" }, status: 403
      end

      if user.admin? && !Rails.env.development? &&
           ScreenedIpAddress.block_admin_login?(user, request.remote_ip)
        return render json: { error: "admin_ip_blocked" }, status: 403
      end

      # Approval / activation / email-confirmation gates — must happen before any
      # API key is minted, otherwise an unactivated or pending-approval user could
      # bypass the browser flow entirely.
      if SiteSetting.must_approve_users? && !user.approved?
        return render json: { error: "not_approved" }, status: 403
      end

      unless user.active && user.email_confirmed?
        return render json: { error: "not_activated" }, status: 403
      end

      # Trust-level / allowed-groups gate — same predicate UserApiKeysController#meets_tl? uses.
      unless user.staff? || user.in_any_groups?(SiteSetting.user_api_key_allowed_groups_map)
        return render json: { error: "insufficient_trust_level" }, status: 403
      end

      # 2FA — delegate to Discourse's own authenticate_second_factor.
      # This (a) consumes backup codes so they can't be replayed,
      # (b) applies per-user 2FA throttling, and (c) returns a structured result.
      if user.totp_enabled? || user.security_keys_enabled?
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

        # If the site enforces a strong 2FA method (security key) and the user
        # only used backup codes, refuse — match the browser flow's posture.
        if SiteSetting.enforce_second_factor != "no" &&
             result.used_2fa_method == UserSecondFactor.methods[:backup_codes] &&
             user.security_keys_enabled?
          return(
            render json: { error: "security_key_required", fallback_to_browser: true },
                   status: 403
          )
        end
      elsif enforce_second_factor_for?(user)
        # Site enforces 2FA but this user has none enrolled — they must enroll
        # via the browser before they can use the app.
        return(
          render json: {
                   error: "second_factor_enrollment_required",
                   fallback_to_browser: true,
                 },
                 status: 403
        )
      end

      approval_token = SecureRandom.urlsafe_base64(32)
      Discourse.redis.setex("#{APPROVAL_PREFIX}#{approval_token}", APPROVAL_TTL_SECS, user.id.to_s)

      render json: {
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

    # POST /sysaru-app/auth/login
    # Redeems a one-shot approval token from #validate plus an explicit
    # `user_approved: true` consent flag, then mints the UserApiKey.
    # No credentials, no 2FA — the token *is* the proof of authentication.
    def login
      params.require(:approval_token)

      unless params[:user_approved].to_s == "true"
        return render json: { error: "approval_required" }, status: 403
      end

      token = params[:approval_token].to_s
      return render json: { error: "invalid_token" }, status: 401 if token.blank?

      # Atomically read+delete the token so a replay can't redeem it twice.
      # GETDEL is available in redis 6.2+ and is what Discourse.redis exposes.
      user_id = Discourse.redis.getdel("#{APPROVAL_PREFIX}#{token}")
      return render json: { error: "invalid_token" }, status: 401 if user_id.blank?

      user = User.find_by(id: user_id.to_i)
      return render json: { error: "invalid_token" }, status: 401 if user.blank?

      # Re-check the suspended/active gates: the token is short-lived, but a
      # user could have been suspended in the 5-minute window between validate
      # and approve. Don't mint a key for a now-disabled account.
      if user.suspended? || !user.active || !user.email_confirmed?
        return render json: { error: "account_unavailable" }, status: 403
      end

      key = mint_user_api_key!(user)

      render json: {
               user_api_key: key.key,
               username: user.username,
               name: user.name,
               avatar_template: user.avatar_template_url,
               trust_level: user.trust_level,
             }
    end

    # GET /sysaru-app/auth/config — public; the app reads this on launch to know
    # which login buttons to render. Named `auth_config` (not `config`) because
    # ActionController::Base#config is a framework accessor; shadowing it
    # causes a SystemStackError when Rails' instrumentation reads logger
    # config during render.
    def auth_config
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
               twitter: SiteSetting.enable_twitter_logins,
               discourse_connect: SiteSetting.enable_discourse_connect,
               site_name: SiteSetting.title,
               allow_new_registrations: SiteSetting.allow_new_registrations,
               invite_only: SiteSetting.invite_only,
               must_approve_users: SiteSetting.must_approve_users,
             }
    end

    # POST /sysaru-app/auth/forgot-password
    # Plugin proxy for password reset. Discourse core's POST
    # /session/forgot_password.json requires a session cookie + matching CSRF
    # token, which a native app cannot realistically obtain. We replicate the
    # core flow inside the plugin (which controls its own CSRF policy) so the
    # mobile app can trigger a reset email without a browser session.
    #
    # Always returns 200 { success: true } regardless of whether the user
    # exists — mirrors the browser flow's posture and prevents account
    # enumeration via timing/response-shape differences.
    def forgot_password
      login = params[:login].to_s.strip
      return render json: { error: "login_required" }, status: 400 if login.blank?

      # IP throttle — same numbers Discourse core uses (see SessionController#forgot_password).
      begin
        RateLimiter
          .new(nil, "sa-forgot-password-#{request.remote_ip}", 6, 1.hour)
          .performed!
      rescue RateLimiter::LimitExceeded
        return render json: { error: "too_many_attempts" }, status: 429
      end

      user = User.find_by_username_or_email(login)
      if user && user.active? && !user.staged?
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

    private

    # Vague error — same shape whether the user exists, the password is wrong,
    # or the password was over-length. Prevents user enumeration.
    def invalid_credentials
      render json: { error: "invalid_credentials" }, status: 401
    end

    def log_failed_login(user)
      return unless user
      UserHistory.create!(
        action: UserHistory.actions[:failed_log_in],
        target_user_id: user.id,
        ip_address: request.remote_ip,
      )
    end

    def security_keys_only?(user)
      user.security_keys_enabled? && !user.totp_enabled?
    end

    def enforce_second_factor_for?(user)
      return false if SiteSetting.enforce_second_factor == "no"
      return true if SiteSetting.enforce_second_factor == "all"
      SiteSetting.enforce_second_factor == "staff" && user.staff?
    end

    # Validate scopes against the site-wide allow-list before creating, matching
    # UserApiKeysController#validate_params. Falls back to a safe default.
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

    # Delegate to Discourse's authenticate_second_factor so backup codes are
    # consumed and per-user 2FA throttling applies. If the client specifies
    # a method, honor it; otherwise try TOTP first, then fall back to backup
    # codes when enrolled. Hardware security keys are never tried here — those
    # users are routed to the browser earlier (security_keys_only? branch),
    # and the server_session arg is only read on the security_key path
    # (SecondFactorManager#authenticate_security_key). Pass {} to make that
    # intent explicit and avoid lazily allocating a redis-backed session for
    # a stateless API call.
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

    def mint_user_api_key!(user)
      scopes = requested_scopes

      client = UserApiKeyClient.find_or_initialize_by(client_id: CLIENT_ID)
      client.application_name = APPLICATION_NAME if client.application_name.blank?
      client.save! if client.new_record? || client.changed?

      # Prevent accumulation — a fresh login replaces any prior key for this client.
      client.keys.where(user_id: user.id).destroy_all

      client.keys.create!(
        user_id: user.id,
        scopes: scopes.map { |name| UserApiKeyScope.new(name: name) },
      )
    end
  end
end
