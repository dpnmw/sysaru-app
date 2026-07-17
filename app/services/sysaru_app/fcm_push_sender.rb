# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module SysaruApp
  # Sends push notifications for the FCM provider by POSTing the logical
  # payload to the relay. The relay reshapes it into the FCM (Android) / APNs
  # (iOS) message format that expo-notifications expects on the device.
  #
  # Private content is already reduced to a generic title upstream by
  # PushClassifier, so only public content (or a generic title) reaches here.
  class FcmPushSender
    SEND_TIMEOUT = 10
    # One re-attempt after a short pause: covers a cold-starting relay (e.g. a
    # scale-to-zero Cloud Run instance) or a restart blip without meaningfully
    # delaying the background job. More than one retry risks duplicate pushes
    # on flaky-but-alive relays, so keep it at one.
    SEND_RETRIES     = 1
    RETRY_WAIT_SECS  = 3

    def self.notify_user(user, title:, body:, data: {})
      subscriptions = FcmSubscription.where(user_id: user.id)
      return if subscriptions.empty?

      base = relay_base_url
      return if base.blank?
      token = relay_token
      image = forum_icon_url

      subscriptions.each do |sub|
        post_to_relay(base, token, sub.fcm_token, sub.platform, title, body, data, image)
      end
    end

    # The forum's apple-touch icon — the same square logo the app's forums
    # screen shows, sourced identically to /site/basic-info
    # (site_controller#basic_info). Rendered as the notification's large icon
    # so each push is branded with the forum it came from. Safe on every
    # notification (public branding, leaks nothing), so no privacy gate.
    def self.forum_icon_url
      url = SiteSetting.site_apple_touch_icon_url
      url.present? ? UrlHelper.absolute(url) : nil
    rescue StandardError
      nil
    end

    # The relay this forum delivers push through. Two sources, admin picks via
    # sysaru_app_push_relay_mode:
    #   provisioned — the URL acmanager assigned at activation (HIDDEN; the admin
    #                 never sees or edits it). This is the managed/Docker-deployed
    #                 relay and replaces the old fixed push.sysaru.app constant.
    #   custom      — a URL the admin entered themselves (e.g. their own CloudRun).
    # No hardcoded fallback: provisioned is blank until a successful activation,
    # so notify_user is a no-op until either activation or a custom URL is set.
    # The open-source plugin therefore ships no relay path to abuse.
    def self.relay_base_url
      url =
        if SiteSetting.sysaru_app_push_relay_mode == "custom"
          SiteSetting.sysaru_app_push_relay_custom_url.to_s.strip
        else
          SiteSetting.sysaru_app_push_relay_provisioned_url.to_s.strip
        end
      url.chomp("/")
    end

    # Bearer token paired with the active relay — the provisioned pass, or the
    # admin's own token when a custom relay is selected.
    def self.relay_token
      if SiteSetting.sysaru_app_push_relay_mode == "custom"
        SiteSetting.sysaru_app_push_relay_token.to_s
      else
        SiteSetting.sysaru_app_push_relay_provisioned_token.to_s
      end
    end

    def self.post_to_relay(base, relay_token, fcm_token, platform, title, body, data, image = nil)
      uri  = URI.parse("#{base}/send")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl      = uri.scheme == "https"
      http.open_timeout = SEND_TIMEOUT
      http.read_timeout = SEND_TIMEOUT

      request = Net::HTTP::Post.new(uri.request_uri, "Content-Type" => "application/json")
      request["Authorization"] = "Bearer #{relay_token}" if relay_token.present?
      request.body = {
        token:    fcm_token,
        platform: platform,
        title:    title,
        body:     body,
        data:     data,
        image:    image,
      }.to_json

      attempts = 0
      begin
        attempts += 1
        response = http.request(request)

        # 5xx/timeout-ish statuses are retryable (relay booting or restarting);
        # 4xx means our request is wrong — retrying can't fix that.
        if response.code.to_i >= 500 && attempts <= SEND_RETRIES
          sleep(RETRY_WAIT_SECS)
          raise Net::HTTPRetriableError.new("relay #{response.code}", response)
        end

        unless (200..299).cover?(response.code.to_i)
          Rails.logger.warn(
            "[SysaruApp::FcmPushSender] Relay returned HTTP #{response.code} " \
            "for token #{fcm_token.to_s[0..7]}... (attempt #{attempts})"
          )
        end
      rescue Net::HTTPRetriableError
        retry
      rescue StandardError => e
        # Connection refused / timeout — typical of a relay that isn't up yet.
        if attempts <= SEND_RETRIES
          sleep(RETRY_WAIT_SECS)
          retry
        end
        Rails.logger.error(
          "[SysaruApp::FcmPushSender] Relay request failed after #{attempts} attempts: #{e.message}"
        )
      end
    end
  end
end
