# frozen_string_literal: true

# name: sysaru-app
# about: Sysaru App — Connects you to the forums you love in a fast, fluid, quality app interface.
# version: 1.0.0
# authors: DPN Media Works
# url: https://sysaru.app

enabled_site_setting :sysaru_app_enabled

register_asset "stylesheets/common/sysaru-admin.scss", :admin

register_svg_icon "mobile-screen"

add_admin_route "sysaru_app.admin.title",
                "sysaru-app",
                use_new_show_route: true,
                icon: "mobile-screen"

require_relative "lib/sysaru_app"
require_relative "lib/sysaru_app/native_login"
require_relative "lib/sysaru_app/login_code"
require_relative "lib/sysaru_app/app_sessions"

after_initialize do
  Discourse::Application.routes.append { mount ::SysaruApp::Engine, at: "/sysaru-app" }

  # Whitelists the redirects the app's browser sign-in can come back on. The
  # app's own scheme is what lets the callback reach this app and not
  # Discourse Hub when both are installed; discourse:// is core's default and
  # stays as the fallback for forums that have not picked this build up yet.
  # /config reports whether the scheme entry is present (app_scheme_redirect)
  # and the app chooses its redirect from that, never by assuming.
  ensure_auth_redirect = -> {
    next unless SiteSetting.sysaru_app_enabled
    SysaruApp::NativeLogin.ensure_auth_redirects!
  }
  ensure_auth_redirect.call
  DiscourseEvent.on(:site_setting_changed) do |name, _old, new_val|
    ensure_auth_redirect.call if name == :sysaru_app_enabled && new_val
  end

  load File.expand_path("app/models/sysaru_app/expo_subscription.rb", __dir__)
  load File.expand_path("app/models/sysaru_app/fcm_subscription.rb", __dir__)
  load File.expand_path("app/models/sysaru_app/push_receipt.rb", __dir__)
  load File.expand_path("app/controllers/sysaru_app/push_controller.rb", __dir__)

  require_relative "app/jobs/regular/sysaru_send_push_notification"
  require_relative "app/jobs/scheduled/sysaru_check_push_receipts"
  require_relative "app/jobs/scheduled/sysaru_prune_orphaned_subscriptions"
  require_relative "app/jobs/scheduled/sysaru_push_license_refresh"
  require_relative "app/jobs/scheduled/sysaru_push_pending_provision_check"
  require_relative "app/jobs/scheduled/sysaru_push_quota_refresh"
  require_relative "app/jobs/scheduled/sysaru_record_app_activity"

  # Analytics: count posts and replies made from the app. Only a successful
  # create made with one of the app's user API keys counts; nothing about the
  # post or its author is stored, just the day's total.
  reloadable_patch do
    ::PostsController.class_eval do
      after_action :sysaru_app_count_post, only: :create

      def sysaru_app_count_post
        return unless response.successful?
        SysaruApp::AppSessions.count_request(request, "posts_from_app")
      rescue StandardError
        nil
      end
      private :sysaru_app_count_post
    end
  end

  DiscourseEvent.on(:notification_created) do |notification|
    next unless SiteSetting.sysaru_app_push_notifications_enabled

    user = notification.user
    next unless user
    next if user.seen_notification_id.to_i >= notification.id

    if (private_push = SysaruApp::PushClassifier.private_push(notification))
      Jobs.enqueue(
        :sysaru_send_push_notification,
        user_id: user.id,
        title:   private_push[:title],
        body:    "",
        data:    private_push[:data],
      )
      next
    end

    topic = notification.topic
    title = topic&.title.presence || SiteSetting.title
    username = notification.data_hash[:display_username].to_s

    post =
      begin
        notification.post
      rescue StandardError
        nil
      end

    post_excerpt =
      if post
        begin
          post.excerpt(140, strip_links: true, text_entities: true)
        rescue StandardError
          nil
        end
      end

    chat_excerpt =
      if [Notification.types[:chat_mention], Notification.types[:chat_message]]
           .include?(notification.notification_type)
        notification.data_hash[:message_excerpt].to_s.presence ||
          begin
            if defined?(Chat::Message) && notification.data_hash[:chat_message_id]
              Chat::Message
                .find_by(id: notification.data_hash[:chat_message_id])
                &.excerpt(140)
            end
          rescue StandardError
            nil
          end
      end

    body =
      case notification.notification_type
      when Notification.types[:mentioned],
           Notification.types[:group_mentioned]
        post_excerpt.present? ? "#{username}: #{post_excerpt}" : "#{username} mentioned you in #{title}"
      when Notification.types[:replied]
        post_excerpt.present? ? "#{username}: #{post_excerpt}" : "#{username} replied to your post in #{title}"
      when Notification.types[:quoted]
        post_excerpt.present? ? "#{username} quoted you: #{post_excerpt}" : "#{username} quoted your post in #{title}"
      when Notification.types[:liked]
        "#{username} liked your post in #{title}"
      when Notification.types[:private_message]
        title = "New Message"
        post_excerpt.present? ? "#{username}: #{post_excerpt}" : "#{username} sent you a message"
      when Notification.types[:posted]
        post_excerpt.present? ? "#{username}: #{post_excerpt}" : "New post in #{title}"
      when Notification.types[:watching_first_post]
        post_excerpt.present? ? "#{username}: #{post_excerpt}" : "New topic: #{title}"
      when Notification.types[:chat_mention],
           Notification.types[:chat_message]
        channel = notification.data_hash[:chat_channel_title].to_s
        title = "Chat"
        chat_excerpt.present? ? "#{username} in #{channel}: #{chat_excerpt}" : "#{username} in #{channel}"
      else
        # Sysaru Vox rooms. Recording is called out rather than folded into
        # "live": someone whose app is closed has no badge to look at, and
        # being recorded is the part they need told.
        if notification.data_hash[:sysaru_vox]
          room_name = notification.data_hash[:room_name].to_s
          title = room_name.presence || title
          if notification.data_hash[:upcoming]
            "#{room_name} starts soon"
          elsif notification.data_hash[:recording]
            "#{room_name} is recording"
          else
            "#{room_name} is live"
          end
        else
          "#{username} — #{title}"
        end
      end

    data = {
      notification_type: notification.notification_type.to_s,
      topic_id:          topic&.id,
      topic_title:       topic&.title,
      post_url:          notification.url,
      base_url:          Discourse.base_url,
      post_number:       notification.post_number,
      is_pm:             notification.notification_type == Notification.types[:private_message],
      is_chat:           [
                           Notification.types[:chat_mention],
                           Notification.types[:chat_message],
                         ].include?(notification.notification_type),
      chat_channel_id:    notification.data_hash[:chat_channel_id],
      chat_channel_title: notification.data_hash[:chat_channel_title],
      chat_message_id:    notification.data_hash[:chat_message_id],
      chat_thread_id:     notification.data_hash[:chat_thread_id],
      room_id:            notification.data_hash[:room_id],
      room_slug:          notification.data_hash[:slug],
      # Lets the app open a recording room with the right framing rather than
      # discovering it after joining.
      is_recording:       notification.data_hash[:recording],
      is_upcoming:        notification.data_hash[:upcoming],
      starts_at:          notification.data_hash[:starts_at],
    }.compact

    Jobs.enqueue(
      :sysaru_send_push_notification,
      user_id: user.id,
      title:   title,
      body:    body,
      data:    data,
    )
  end

  require_relative "lib/sysaru_app/video_thumbnail_patch"

  require_relative "app/jobs/scheduled/sysaru_heartbeat"
end
