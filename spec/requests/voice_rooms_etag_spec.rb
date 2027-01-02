# frozen_string_literal: true

require "rails_helper"

describe "Voice rooms in the config etag" do
  before { SiteSetting.sysaru_app_enabled = true }

  def vox(enabled:, configured:)
    livekit = Module.new
    livekit.define_singleton_method(:configured?) { configured }
    RSpec::Mocks::ConstantMutator.stub("SysaruVox", Module.new)
    RSpec::Mocks::ConstantMutator.stub("SysaruVox::Livekit", livekit)
    without_partial_double_verification do
      allow(SiteSetting).to receive(:sysaru_vox_enabled).and_return(enabled)
    end
  end

  def read(etag = nil)
    get "/sysaru-app/config.json", headers: etag ? { "If-None-Match" => etag } : {}
    response.headers["ETag"]
  end

  def served
    expect(response.status).to eq(200)
    response.parsed_body["voice_rooms"]
  end

  it "sends the new value when Vox is installed and set up" do
    old = read
    expect(served).to eq(false)

    vox(enabled: true, configured: true)
    read(old)

    expect(served).to eq(true)
  end

  it "sends the new value when Vox is turned off, and again when it is turned on" do
    vox(enabled: true, configured: true)
    on = read
    expect(served).to eq(true)

    vox(enabled: false, configured: true)
    off = read(on)
    expect(served).to eq(false)

    vox(enabled: true, configured: true)
    read(off)
    expect(served).to eq(true)
  end

  it "sends the new value when the LiveKit setup is removed" do
    vox(enabled: true, configured: true)
    old = read

    vox(enabled: true, configured: false)
    read(old)

    expect(served).to eq(false)
  end

  it "answers 304 while voice rooms stay on" do
    vox(enabled: true, configured: true)
    read(read)

    expect(response.status).to eq(304)
  end

  it "answers 304 while voice rooms stay off" do
    vox(enabled: false, configured: true)
    etag = read

    vox(enabled: true, configured: false)
    read(etag)

    expect(response.status).to eq(304)
  end
end
