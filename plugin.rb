# frozen_string_literal: true

# name: sysaru-app
# about: A Social App for Online Communities
# version: 1.0.0
# authors: DPN Media Works
# url: https://sysaru.com

enabled_site_setting :sysaru_app_enabled

register_asset "stylesheets/common/sysaru-admin.scss", :admin

register_svg_icon "mobile-screen"

add_admin_route "sysaru_app.admin.title",
                "sysaru-app",
                use_new_show_route: true,
                icon: "mobile-screen"

# Boot guard. Discourse evaluates this file inside Plugin::Instance#activate!
# with no rescue of its own, and notify_after_initialize re-raises anything
# that is not a missing table during a first migration. An exception raised
# from here therefore fails the whole boot, and a failed boot fails
# ./launcher rebuild, which stopped the running container before it started
# bootstrapping. The forum goes down and stays down.
#
# So nothing in this file is allowed to raise. What the guard guarantees is
# that the forum boots: a load failure leaves the plugin completely
# uninitialised, and a failure part way through after_initialize leaves
# whatever registered before it in place, because that cannot be unwound.
# Either way it is a support ticket rather than an outage.
#
# ScriptError is named alongside StandardError because a syntax error in a
# required file is a ScriptError, which would otherwise go straight past the
# rescue, and a broken file is the likeliest way a bad release lands here.
#
# Rails.logger does not exist yet during activate!, which runs from
# config/application.rb, so the reporter falls back to stderr. Calling it
# unguarded is itself a way to fail the boot.
sysaru_app_boot_failed = ->(phase, e) do
  message = "[SysaruApp] #{phase} failed, plugin inactive: #{e.class}: #{e.message}\n" +
    Array(e.backtrace).first(10).join("\n")
  logger = (defined?(Rails) && Rails.respond_to?(:logger)) ? Rails.logger : nil
  logger ? logger.error(message) : STDERR.puts(message)
end
sysaru_app_loaded = true

begin
  require_relative "lib/sysaru_app"
  require_relative "lib/sysaru_app/native_login"
  require_relative "lib/sysaru_app/login_code"
  require_relative "lib/sysaru_app/app_sessions"

  Rails.application.config.filter_parameters += [:login_code, /\Acode\z/]
rescue StandardError, ScriptError => e
  sysaru_app_loaded = false
  sysaru_app_boot_failed.call("load", e)
end

after_initialize do
  # The required files above did not load, so nothing below can run.
  next unless sysaru_app_loaded

  Discourse::Application.routes.append { mount ::SysaruApp::Engine, at: "/sysaru-app" }

  # Adds this plugin's entries to core's allowed_user_api_auth_redirects.
  ensure_auth_redirect = -> {
    next unless SiteSetting.sysaru_app_enabled
    SysaruApp::NativeLogin.ensure_auth_redirects!
  }
  ensure_auth_redirect.call
  DiscourseEvent.on(:site_setting_changed) do |name, _old, new_val|
    ensure_auth_redirect.call if name == :sysaru_app_enabled && new_val
  end

  require_relative "lib/sysaru_app/features_video_role"
  require_relative "lib/sysaru_app/topic_list_reactions"

  register_modifier(:include_discourse_reactions_data_on_topic_list) do |value, _user|
    value || SysaruApp::TopicListReactions.enabled?
  end

  load File.expand_path("app/models/sysaru_app/push_subscription.rb", __dir__)
  load File.expand_path("app/controllers/sysaru_app/push_controller.rb", __dir__)

  require_relative "app/jobs/regular/sysaru_send_push_notification"
  require_relative "app/jobs/scheduled/sysaru_prune_orphaned_subscriptions"
  require_relative "app/jobs/scheduled/sysaru_push_license_refresh"
  require_relative "app/jobs/scheduled/sysaru_push_pending_provision_check"
  require_relative "app/jobs/scheduled/sysaru_push_quota_refresh"
  require_relative "app/jobs/scheduled/sysaru_record_app_activity"

  # Analytics: count successful creates made with one of this plugin's user
  # API keys. Nothing about the post or its author is stored, only the total.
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

  reloadable_patch do
    ::UploadsController.class_eval do
      before_action :sysaru_app_check_video_role, only: SysaruApp::FeaturesVideoRole::ACTIONS

      def sysaru_app_check_video_role
        message = SysaruApp::FeaturesVideoRole.refusal(self)
        render_json_error(message, status: 422) if message
      rescue StandardError => e
        SysaruApp::FeaturesVideoRole.log_fault(e)
        nil
      end
      private :sysaru_app_check_video_role
    end
  end

  DiscourseEvent.on(:notification_created) do |notification|
    next unless SiteSetting.sysaru_app_push_notifications_enabled

    user = notification.user
    next unless user
    next if user.do_not_disturb?
    next if user.seen_notification_id.to_i >= notification.id
    next unless SysaruApp::PushDirectChat.first_for?(user.id, notification)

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
        # Sysaru Vox notifications: recording is called out separately from
        # live.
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

  DiscourseEvent.on(:push_notification) do |user, payload|
    SysaruApp::PushDirectChat.deliver(user, payload)
  end

  on(:sysaru_pay_membership_grace) do |user, details|
    SysaruApp::PushMembership.deliver(user, :grace, details)
  end

  on(:sysaru_pay_membership_ending) do |user, details|
    SysaruApp::PushMembership.deliver(user, :ending, details)
  end

  require_relative "lib/sysaru_app/support_report"
  require_relative "lib/sysaru_app/membership_locks"
  require_relative "lib/sysaru_app/video_thumbnail_patch"
  require_relative "app/jobs/onceoff/sysaru_app_locked_topic_pictures"

  on(:post_process_cooked) do |doc, post|
    SysaruApp::VideoThumbnailPatch.show_to_readers(doc, post)
  end

  require_relative "app/jobs/scheduled/sysaru_heartbeat"
rescue StandardError, ScriptError => e
  sysaru_app_boot_failed.call("initialization", e)
end
