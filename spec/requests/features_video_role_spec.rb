# frozen_string_literal: true

require "rails_helper"

describe "Video role on the Features tab" do
  fab!(:admin)
  fab!(:moderator)
  fab!(:newcomer) { Fabricate(:user, trust_level: TrustLevel[1]) }
  fab!(:regular) { Fabricate(:user, trust_level: TrustLevel[2]) }

  let(:refusal) { I18n.t("sysaru_app.errors.video_role") }

  before do
    SiteSetting.sysaru_app_enabled = true
    SiteSetting.sysaru_app_video_thumbnails_enabled = true
    SiteSetting.sysaru_app_video_min_role = "tl2"
    SiteSetting.sysaru_app_video_role_for_posts = true
    SiteSetting.sysaru_app_video_role_for_messages = false
    SiteSetting.authorized_extensions = "mp4|png|jpg|txt"
  end

  def app_headers(user)
    key = Fabricate(:user_api_key, user: user, scopes: [UserApiKeyScope.new(name: "write")])
    { "User-Api-Key" => key.key }
  end

  def file(name, type = "video/mp4")
    path = Tempfile.new(["upload", File.extname(name)]).path
    File.binwrite(path, "x" * 64)
    Rack::Test::UploadedFile.new(path, type, true, original_filename: name)
  end

  def upload(user, name: "clip.mp4", upload_type: "composer", extra: {})
    post "/uploads.json",
         params: { upload_type: upload_type, file: file(name) }.merge(extra),
         headers: user ? app_headers(user) : {}
  end

  def refused?
    response.status == 422 && response.parsed_body["errors"] == [refusal]
  end

  describe "uploads#create" do
    it "refuses a post video from an app key below the role" do
      upload(newcomer)

      expect(refused?).to eq(true)
    end

    it "lets an app key at the role upload" do
      upload(regular)

      expect(refused?).to eq(false)
    end

    it "lets staff upload whatever the role" do
      SiteSetting.sysaru_app_video_min_role = "staff"
      upload(moderator)
      expect(refused?).to eq(false)

      upload(admin)
      expect(refused?).to eq(false)
    end

    it "refuses a member below staff when the role is staff" do
      SiteSetting.sysaru_app_video_min_role = "staff"
      upload(regular)

      expect(refused?).to eq(true)
    end

    it "treats the file name in any letter case" do
      upload(newcomer, name: "CLIP.MP4")

      expect(refused?).to eq(true)
    end

    it "does not touch a website session" do
      sign_in(newcomer)
      post "/uploads.json", params: { upload_type: "composer", file: file("clip.mp4") }

      expect(refused?).to eq(false)
    end

    it "does not touch an image from an app key" do
      upload(newcomer, name: "photo.png")

      expect(refused?).to eq(false)
    end

    it "does not touch an upload type it does not know" do
      upload(newcomer, upload_type: "card_background")
      expect(refused?).to eq(false)
    end

    it "does not touch the video when the Video Upload Button is off" do
      SiteSetting.sysaru_app_video_thumbnails_enabled = false
      upload(newcomer)

      expect(refused?).to eq(false)
    end

    it "does not touch the video when the plugin is off" do
      SiteSetting.sysaru_app_enabled = false
      upload(newcomer)

      expect(refused?).to eq(false)
    end

    it "lets a post video through with the posts switch off" do
      SiteSetting.sysaru_app_video_role_for_posts = false
      upload(newcomer)

      expect(refused?).to eq(false)
    end

    it "lets a message video through with the messages switch off" do
      upload(newcomer, extra: { for_private_message: "true" })

      expect(refused?).to eq(false)
    end

    it "refuses a message video with the messages switch on" do
      SiteSetting.sysaru_app_video_role_for_messages = true
      upload(newcomer, extra: { for_private_message: "true" })

      expect(refused?).to eq(true)
    end

    it "does not apply the post switch to a message" do
      SiteSetting.sysaru_app_video_role_for_posts = true
      SiteSetting.sysaru_app_video_role_for_messages = false

      upload(newcomer, extra: { for_private_message: "true" })

      expect(refused?).to eq(false)
    end

    it "refuses a chat video with the messages switch on and lets it through with it off" do
      SiteSetting.sysaru_app_video_role_for_messages = true
      upload(newcomer, upload_type: "chat-composer")
      expect(refused?).to eq(true)

      SiteSetting.sysaru_app_video_role_for_messages = false
      upload(newcomer, upload_type: "chat-composer")
      expect(refused?).to eq(false)
    end

    it "does not apply the post switch to chat" do
      SiteSetting.sysaru_app_video_role_for_posts = true
      upload(newcomer, upload_type: "chat-composer")

      expect(refused?).to eq(false)
    end

    it "lets a request with no file name or no type through" do
      post "/uploads.json", params: { upload_type: "composer" }, headers: app_headers(newcomer)
      expect(refused?).to eq(false)

      post "/uploads.json", params: { file: file("clip.mp4") }, headers: app_headers(newcomer)
      expect(refused?).to eq(false)
    end

    it "lets the upload through and logs when the check fails" do
      allow(SysaruApp::FeaturesVideoRole).to receive(:evaluate).and_raise(StandardError, "boom")
      allow(Rails.logger).to receive(:error)

      upload(newcomer)

      expect(refused?).to eq(false)
      expect(Rails.logger).to have_received(:error).with(/video role check failed/)
    end
  end

  describe "the direct routes" do
    before do
      SiteSetting.enable_direct_s3_uploads = true
      setup_s3
    end

    it "refuses generate_presigned_put for a post video below the role" do
      post "/uploads/generate-presigned-put.json",
           params: { file_name: "clip.mp4", file_size: 1024, type: "composer" },
           headers: app_headers(newcomer)

      expect(refused?).to eq(true)
    end

    it "refuses create_multipart for a post video below the role" do
      post "/uploads/create-multipart.json",
           params: { file_name: "clip.mp4", file_size: 1024, upload_type: "composer" },
           headers: app_headers(newcomer)

      expect(refused?).to eq(true)
    end

    it "lets staff and members at the role through" do
      post "/uploads/generate-presigned-put.json",
           params: { file_name: "clip.mp4", file_size: 1024, type: "composer" },
           headers: app_headers(regular)
      expect(refused?).to eq(false)

      post "/uploads/create-multipart.json",
           params: { file_name: "clip.mp4", file_size: 1024, upload_type: "composer" },
           headers: app_headers(moderator)
      expect(refused?).to eq(false)
    end

    it "does not touch the website or an image" do
      sign_in(newcomer)
      post "/uploads/generate-presigned-put.json",
           params: { file_name: "clip.mp4", file_size: 1024, type: "composer" }
      expect(refused?).to eq(false)

      post "/uploads/generate-presigned-put.json",
           params: { file_name: "photo.png", file_size: 1024, type: "composer" },
           headers: app_headers(newcomer)
      expect(refused?).to eq(false)
    end

    it "reads the message marker as true or as \"true\"" do
      SiteSetting.sysaru_app_video_role_for_messages = true

      post "/uploads/create-multipart.json",
           params: {
             file_name: "clip.mp4",
             file_size: 1024,
             upload_type: "composer",
             for_private_message: true,
           },
           as: :json,
           headers: app_headers(newcomer)
      expect(refused?).to eq(true)

      post "/uploads/create-multipart.json",
           params: {
             file_name: "clip.mp4",
             file_size: 1024,
             upload_type: "composer",
             for_private_message: "true",
           },
           headers: app_headers(newcomer)
      expect(refused?).to eq(true)
    end

    it "applies the chat and message switches" do
      post "/uploads/generate-presigned-put.json",
           params: { file_name: "clip.mp4", file_size: 1024, type: "chat-composer" },
           headers: app_headers(newcomer)
      expect(refused?).to eq(false)

      SiteSetting.sysaru_app_video_role_for_messages = true
      post "/uploads/generate-presigned-put.json",
           params: { file_name: "clip.mp4", file_size: 1024, type: "chat-composer" },
           headers: app_headers(newcomer)
      expect(refused?).to eq(true)

      post "/uploads/create-multipart.json",
           params: {
             file_name: "clip.mp4",
             file_size: 1024,
             upload_type: "composer",
             for_private_message: "true",
           },
           headers: app_headers(newcomer)
      expect(refused?).to eq(true)
    end
  end

  describe "the Features page" do
    before { sign_in(admin) }

    def flags
      get "/admin/plugins/sysaru-app/features/flags.json"
      response.parsed_body
    end

    it "reads both switches with posts on and messages off by default" do
      body = flags

      expect(body["video_role_for_posts"]).to eq(true)
      expect(body["video_role_for_messages"]).to eq(false)
    end

    it "saves both switches off and on" do
      put "/admin/plugins/sysaru-app/features/flags.json",
          params: { video_role_for_posts: false, video_role_for_messages: true }
      expect(response.status).to eq(200)
      expect(SiteSetting.sysaru_app_video_role_for_posts).to eq(false)
      expect(SiteSetting.sysaru_app_video_role_for_messages).to eq(true)

      put "/admin/plugins/sysaru-app/features/flags.json",
          params: { video_role_for_posts: "true", video_role_for_messages: "false" }
      expect(SiteSetting.sysaru_app_video_role_for_posts).to eq(true)
      expect(SiteSetting.sysaru_app_video_role_for_messages).to eq(false)
    end

    it "leaves a switch alone when its field is not sent" do
      SiteSetting.sysaru_app_video_role_for_messages = true
      put "/admin/plugins/sysaru-app/features/flags.json", params: { video_role_for_posts: false }

      expect(SiteSetting.sysaru_app_video_role_for_messages).to eq(true)
    end
  end

  describe "the config the app reads" do
    it "sends both switches as real booleans" do
      get "/sysaru-app/config.json"
      video = response.parsed_body["video_upload"]

      expect(video["role_for_posts"]).to eq(true)
      expect(video["role_for_messages"]).to eq(false)

      SiteSetting.sysaru_app_video_role_for_posts = false
      SiteSetting.sysaru_app_video_role_for_messages = true
      get "/sysaru-app/config.json"
      video = response.parsed_body["video_upload"]

      expect(video["role_for_posts"]).to eq(false)
      expect(video["role_for_messages"]).to eq(true)
    end
  end
end
