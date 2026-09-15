# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

module SysaruApp
  class PushSender
    SEND_TIMEOUT = 10
    SEND_RETRIES     = 1
    RETRY_WAIT_SECS  = 3

    def self.notify_user(user, title:, body:, data: {})
      # Nothing can be delivered while provisioning is pending.
      return if SiteSetting.sysaru_app_push_relay_mode == "provisioned" &&
        PushLicense.pending_provisioning?

      subscriptions = PushSubscription.where(user_id: user.id)
      return if subscriptions.empty?

      base = relay_base_url
      return if base.blank?
      token = relay_token
      image = forum_icon_url

      delivered = 0
      failed = 0
      subscriptions.each do |sub|
        if post_to_relay(base, token, sub.device_token, sub.platform, title, body, data, image)
          delivered += 1
        else
          failed += 1
        end
      end
      record_analytics(data, delivered, failed)
    end

    # Daily totals for the Analytics tab. Test sends are not counted.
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

    # Fallback used when no address is stored.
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

    def self.post_to_relay(base, relay_token, device_token, platform, title, body, data, image = nil)
      uri  = URI.parse("#{base}/send")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl      = uri.scheme == "https"
      http.open_timeout = SEND_TIMEOUT
      http.read_timeout = SEND_TIMEOUT

      request = Net::HTTP::Post.new(uri.request_uri, "Content-Type" => "application/json")
      request["Authorization"] = "Bearer #{relay_token}" if relay_token.present?
      request.body = {
        token:    device_token,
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
            "[SysaruApp::PushSender] Relay returned HTTP #{response.code} " \
            "for token #{device_token.to_s[0..7]}... (attempt #{attempts})"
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
          "[SysaruApp::PushSender] Relay request failed after #{attempts} attempts: #{e.message}"
        )
      end
      delivered
    end
  end
end
