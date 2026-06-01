# frozen_string_literal: true

module Jobs
  class SysaruSendPushNotification < ::Jobs::Base
    def execute(args)
      return unless SiteSetting.sysaru_app_push_notifications_enabled

      user = User.find_by(id: args[:user_id])
      return unless user

      sender =
        if SiteSetting.sysaru_app_push_provider == "fcm"
          SysaruApp::FcmPushSender
        else
          SysaruApp::PushSender
        end

      sender.notify_user(
        user,
        title: args[:title].to_s,
        body:  args[:body].to_s,
        data:  (args[:data] || {}).symbolize_keys,
      )
    end
  end
end
