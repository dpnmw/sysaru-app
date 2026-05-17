# frozen_string_literal: true

module Jobs
  class SysaruCheckPushReceipts < ::Jobs::Scheduled
    every 30.minutes

    def execute(_args)
      return unless SiteSetting.sysaru_app_push_notifications_enabled
      SysaruApp::PushSender.check_receipts
    end
  end
end
