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

    def self.notify_user(user, title:, body:, data: {})
      subscriptions = FcmSubscription.where(user_id: user.id)
      return if subscriptions.empty?

      base = relay_base_url
      return if base.blank?
      relay_token = SiteSetting.sysaru_app_push_relay_token.to_s
      image = forum_icon_url

      subscriptions.each do |sub|
        post_to_relay(base, relay_token, sub.fcm_token, sub.platform, title, body, data, image)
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

    # The configured Sysaru Relay URL. NO hardcoded fallback — the relay is
    # provisioned per forum and its URL is set only after the push add-on is
    # activated (see AdminNotifications#activate_relay). Blank until then, which
    # makes notify_user a no-op — push simply doesn't send without a relay.
    # Deliberately no path in source, so the open-source plugin exposes no relay
    # to abuse.
    def self.relay_base_url
      SiteSetting.sysaru_app_push_relay_custom_url.to_s.strip.chomp("/")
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

      response = http.request(request)

      unless (200..299).cover?(response.code.to_i)
        Rails.logger.warn(
          "[SysaruApp::FcmPushSender] Relay returned HTTP #{response.code} " \
          "for token #{fcm_token.to_s[0..7]}..."
        )
      end
    rescue StandardError => e
      Rails.logger.error("[SysaruApp::FcmPushSender] Relay request failed: #{e.message}")
    end
  end
end
