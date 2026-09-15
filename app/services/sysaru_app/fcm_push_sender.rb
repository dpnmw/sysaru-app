# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module SysaruApp
  class FcmPushSender
    SEND_TIMEOUT = 10
    SEND_RETRIES     = 1
    RETRY_WAIT_SECS  = 3

    def self.notify_user(user, title:, body:, data: {})
      # Activated but the relay isn't provisioned in acmanager yet: nothing can
      # deliver, so don't fire notifications at the default host with a bearer
      # it won't accept. The hourly pending re-check flips this off.
      return if SiteSetting.sysaru_app_push_relay_mode == "provisioned" &&
        PushLicense.pending_provisioning?

      subscriptions = FcmSubscription.where(user_id: user.id)
      return if subscriptions.empty?

      base = relay_base_url
      return if base.blank?
      token = relay_token
      image = forum_icon_url

      delivered = 0
      failed = 0
      subscriptions.each do |sub|
        if post_to_relay(base, token, sub.fcm_token, sub.platform, title, body, data, image)
          delivered += 1
        else
          failed += 1
        end
      end
      record_analytics(data, delivered, failed)
    end

    # Daily totals for the Analytics tab: alerts the relay accepted, by
    # category, and alerts it refused. Test pushes from the admin tab are left
    # out so trying the relay does not show up as member activity.
    def self.record_analytics(data, delivered, failed)
      type = (data || {})[:notification_type] || (data || {})["notification_type"]
      return if type.to_s == "test"

      category = SysaruApp::DailyStat.push_category(type)
      SysaruApp::DailyStat.increment!("push_sent.#{category}", delivered)
      SysaruApp::DailyStat.increment!("push_failed", failed)
    rescue StandardError
      nil
    end

    def self.forum_icon_url
      url = SiteSetting.site_apple_touch_icon_url
      url.present? ? UrlHelper.absolute(url) : nil
    rescue StandardError
      nil
    end

    # The managed relay. Every Sysaru-branded forum posts here and identifies
    # itself by its own bearer token, so acmanager provisions a token rather
    # than a host and never needs to send a URL at all. Also the fallback when
    # the provisioned setting is blank, so a bad licence refresh degrades the
    # URL without silencing push entirely.
    DEFAULT_PROVISIONED_URL = "https://pusher.sysaru.app"

    def self.relay_base_url
      url =
        if SiteSetting.sysaru_app_push_relay_mode == "custom"
          SiteSetting.sysaru_app_push_relay_custom_url.to_s.strip
        else
          SiteSetting.sysaru_app_push_relay_provisioned_url.to_s.strip
            .presence || DEFAULT_PROVISIONED_URL
        end
      url.chomp("/")
    end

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
      delivered = false
      begin
        attempts += 1
        response = http.request(request)

        if response.code.to_i >= 500 && attempts <= SEND_RETRIES
          sleep(RETRY_WAIT_SECS)
          raise Net::HTTPRetriableError.new("relay #{response.code}", response)
        end

        delivered = (200..299).cover?(response.code.to_i)
        unless delivered
          Rails.logger.warn(
            "[SysaruApp::FcmPushSender] Relay returned HTTP #{response.code} " \
            "for token #{fcm_token.to_s[0..7]}... (attempt #{attempts})"
          )
        end
      rescue Net::HTTPRetriableError
        retry
      rescue StandardError => e
        if attempts <= SEND_RETRIES
          sleep(RETRY_WAIT_SECS)
          retry
        end
        Rails.logger.error(
          "[SysaruApp::FcmPushSender] Relay request failed after #{attempts} attempts: #{e.message}"
        )
      end
      delivered
    end
  end
end
