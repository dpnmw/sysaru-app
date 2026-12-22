# frozen_string_literal: true

require "rails_helper"

describe SysaruApp::NativeAuthController do
  fab!(:member, :user)
  fab!(:other_member, :user)
  fab!(:app_client) do
    UserApiKeyClient.create!(
      client_id: SysaruApp::NativeAuthController::CLIENT_ID,
      application_name: SysaruApp::NativeAuthController::APPLICATION_NAME,
    )
  end
  fab!(:other_client) { Fabricate(:user_api_key_client) }

  before do
    SiteSetting.sysaru_app_enabled = true
    SiteSetting.sysaru_app_native_login_enabled = true
  end

  def sign_in(user)
    token = SecureRandom.urlsafe_base64(32)
    Discourse.redis.setex(
      "#{SysaruApp::NativeAuthController::APPROVAL_PREFIX}#{token}",
      300,
      { user_id: user.id, password_salt: user.user_password&.password_salt }.to_json,
    )
    post "/sysaru-app/auth/login.json", params: { approval_token: token, user_approved: "true" }
    expect(response.status).to eq(200)
    response.parsed_body["user_api_key"]
  end

  def key_for(raw)
    UserApiKey.with_key(raw).first
  end

  def make_key(user, client, last_used_at:, revoked_at: nil)
    Fabricate(
      :user_api_key,
      user: user,
      client: client,
      last_used_at: last_used_at,
      revoked_at: revoked_at,
    )
  end

  def app_keys_of(user)
    app_client.keys.where(user_id: user.id)
  end

  it "caps the keys a member holds at ten" do
    expect(SysaruApp::NativeAuthController::MAX_KEYS_PER_MEMBER).to eq(10)
  end

  it "keeps the first sign in working when the member signs in on a second device" do
    first = sign_in(member)
    second = sign_in(member)

    expect(first).not_to eq(second)
    expect(key_for(first)).to be_present
    expect(key_for(second)).to be_present
    expect(app_keys_of(member).count).to eq(2)

    get "/session/current.json", headers: { "User-Api-Key" => first }
    expect(response.status).to eq(200)
    expect(response.parsed_body["current_user"]["id"]).to eq(member.id)
  end

  it "removes only the least recently used key on the eleventh sign in" do
    keys =
      (1..10).map { |i| make_key(member, app_client, last_used_at: (20 - i).hours.ago) }
    oldest = keys.first

    raw = sign_in(member)

    remaining = app_keys_of(member)
    expect(remaining.count).to eq(10)
    expect(UserApiKey.exists?(oldest.id)).to eq(false)
    expect(keys.drop(1).map { |k| UserApiKey.exists?(k.id) }).to all(eq(true))
    expect(key_for(raw)).to be_present
  end

  it "keeps the new key when every other key was used later" do
    keys = (1..10).map { |i| make_key(member, app_client, last_used_at: i.minutes.from_now) }

    raw = sign_in(member)

    expect(key_for(raw)).to be_present
    expect(app_keys_of(member).count).to eq(10)
    expect(UserApiKey.exists?(keys.first.id)).to eq(false)
    expect(keys.drop(1).map { |k| UserApiKey.exists?(k.id) }).to all(eq(true))
  end

  it "removes a revoked key and does not count it towards the ten" do
    live = (1..9).map { |i| make_key(member, app_client, last_used_at: (20 - i).hours.ago) }
    revoked =
      make_key(member, app_client, last_used_at: 1.minute.ago, revoked_at: 1.hour.ago)

    raw = sign_in(member)

    expect(UserApiKey.exists?(revoked.id)).to eq(false)
    expect(live.map { |k| UserApiKey.exists?(k.id) }).to all(eq(true))
    expect(key_for(raw)).to be_present
    expect(app_keys_of(member).count).to eq(10)
  end

  it "leaves another member's keys and another client's keys alone" do
    others_keys =
      (1..12).map { |i| make_key(other_member, app_client, last_used_at: i.hours.ago) }
    other_client_keys =
      (1..12).map { |i| make_key(member, other_client, last_used_at: i.hours.ago) }
    other_client_revoked =
      make_key(member, other_client, last_used_at: 1.hour.ago, revoked_at: 1.hour.ago)

    sign_in(member)

    expect(others_keys.map { |k| UserApiKey.exists?(k.id) }).to all(eq(true))
    expect(other_client_keys.map { |k| UserApiKey.exists?(k.id) }).to all(eq(true))
    expect(UserApiKey.exists?(other_client_revoked.id)).to eq(true)
    expect(app_keys_of(member).count).to eq(1)
  end

  describe "a password change in core" do
    def change_password(user, revoke:)
      user.password = "hg9ow8yHG32O"
      user.password_required!
      user.revoke_connected_apps_on_password_change = revoke
      user.save!
    end

    it "signs the member out of the app when they choose to sign out connected apps" do
      first = sign_in(member)
      second = sign_in(member)

      change_password(member, revoke: true)

      expect(key_for(first).revoked_at).to be_present
      expect(key_for(second).revoked_at).to be_present
    end

    it "keeps the keys when they do not choose to" do
      first = sign_in(member)
      second = sign_in(member)

      change_password(member, revoke: false)

      expect(key_for(first).revoked_at).to be_nil
      expect(key_for(second).revoked_at).to be_nil
    end
  end
end
