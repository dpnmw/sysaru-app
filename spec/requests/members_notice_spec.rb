# frozen_string_literal: true

require "rails_helper"

describe "Members only notice" do
  fab!(:admin)
  fab!(:member, :user)
  fab!(:plan_group, :group)
  fab!(:other_group, :group)

  let(:saved) { [] }
  let(:everyone) { Group::AUTO_GROUPS[:everyone] }

  before do
    SiteSetting.sysaru_app_enabled = true
    ActiveRecord::Base
      .connection
      .create_table(:spec_pay_plans, temporary: true) { |t| t.integer :group_id }
  end

  def pay_switch(value)
    without_partial_double_verification do
      allow(SiteSetting).to receive(:sysaru_pay_enabled).and_return(value)
    end
  end

  def constant(name, value)
    RSpec::Mocks::ConstantMutator.stub(name, value)
  end

  def with_pay(enabled = true)
    stored = saved
    access = Module.new
    access.define_singleton_method(:mappings) { stored.map(&:dup) }
    constant("SysaruPay", Module.new)
    constant("SysaruPay::CategoryAccess", access)
    constant(
      "SysaruPay::Plan",
      Class.new(ActiveRecord::Base) { self.table_name = "spec_pay_plans" },
    )
    pay_switch(enabled)
  end

  def plan(group = plan_group)
    SysaruPay::Plan.create!(group_id: group&.id)
  end

  def permit(category, permissions)
    category.set_permissions(permissions)
    category.save!
    category
  end

  def category(permissions = nil)
    made = Fabricate(:category)
    permissions ? permit(made, permissions) : made
  end

  def preview_category(extra = {})
    category({ everyone => :readonly, plan_group.id => :full }.merge(extra))
  end

  def map(category, mode: "read_only_preview", plans: [plan])
    saved << { "category_id" => category.id, "plan_ids" => plans.map(&:id), "mode" => mode }
    category
  end

  def config
    get "/sysaru-app/config.json"
    expect(response.status).to eq(200)
    response.parsed_body
  end

  def served
    config["membership_notice_categories"]
  end

  def revalidate(etag)
    get "/sysaru-app/config.json", headers: { "If-None-Match" => etag }
  end

  describe "the list the app reads" do
    it "is on by default and holds a category whose preview permissions are in force" do
      expect(SiteSetting.sysaru_app_members_notice).to eq(true)
      with_pay
      locked = map(preview_category)

      expect(served).to eq([locked.id])
    end

    it "is an empty list, never absent, when Pay has no mappings" do
      with_pay

      expect(config).to include("membership_notice_categories" => [])
    end

    it "is empty without Pay" do
      expect(config).to include("membership_notice_categories" => [])
    end

    it "is empty while Pay is turned off" do
      with_pay(false)
      map(preview_category)

      expect(served).to eq([])
    end

    it "is empty while the switch is off" do
      with_pay
      map(preview_category)
      SiteSetting.sysaru_app_members_notice = false

      expect(served).to eq([])
    end

    it "does not need the profile switch, and the profile flag does not need this one" do
      with_pay
      locked = map(preview_category)
      SiteSetting.sysaru_app_membership_in_profiles = false

      expect(served).to eq([locked.id])

      SiteSetting.sysaru_app_membership_in_profiles = true
      SiteSetting.sysaru_app_members_notice = false

      expect(config["membership_profiles"]).to eq(true)
    end

    it "is empty when Pay has no category access code" do
      constant("SysaruPay", Module.new)
      pay_switch(true)

      expect(served).to eq([])
    end

    it "is empty when reading the mappings raises" do
      with_pay
      map(preview_category)
      allow(SysaruPay::CategoryAccess).to receive(:mappings).and_raise(StandardError, "broken")

      expect(served).to eq([])
    end

    it "is empty when reading the plans raises" do
      with_pay
      map(preview_category)
      allow(SysaruPay::Plan).to receive(:where).and_raise(StandardError, "broken")

      expect(served).to eq([])
    end

    it "is empty when reading its own setting raises" do
      with_pay
      map(preview_category)
      allow(SiteSetting).to receive(:sysaru_app_members_notice).and_raise(StandardError, "broken")

      expect(served).to eq([])
    end

    it "leaves out a members only mapping whatever the permissions say" do
      with_pay
      map(preview_category, mode: "members_only")
      map(category({ plan_group.id => :full }), mode: "members_only")

      expect(served).to eq([])
    end

    it "leaves out a mapping that was saved and never applied" do
      with_pay
      map(category)

      expect(served).to eq([])
    end

    it "leaves out a category once everyone can post again" do
      with_pay
      locked = map(preview_category)
      permit(locked, { everyone => :full, plan_group.id => :full })

      expect(served).to eq([])
    end

    it "leaves out a category once everyone can reply" do
      with_pay
      locked = map(preview_category)
      permit(locked, { everyone => :create_post, plan_group.id => :full })

      expect(served).to eq([])
    end

    it "leaves out a category once the plan group loses full" do
      with_pay
      locked = map(preview_category)
      permit(locked, { everyone => :readonly, plan_group.id => :create_post })

      expect(served).to eq([])

      permit(locked, { everyone => :readonly, other_group.id => :full })

      expect(served).to eq([])
    end

    it "leaves out a category once it is hidden from everyone" do
      with_pay
      locked = map(preview_category)
      permit(locked, { plan_group.id => :full })
      sign_in(admin)

      expect(served).to eq([])
    end

    it "keeps a category that other groups were added to" do
      with_pay
      locked = map(preview_category(other_group.id => :full))

      expect(served).to eq([locked.id])
    end

    it "needs only one of the mapping's plan groups to have full" do
      with_pay
      locked = map(preview_category, plans: [plan(other_group), plan])

      expect(served).to eq([locked.id])
    end

    it "leaves out a mapping whose plans have no group, are gone or are none" do
      with_pay
      map(preview_category, plans: [plan(nil)])
      map(preview_category, plans: [SysaruPay::Plan.new(id: 987_654)])
      map(preview_category, plans: [])

      expect(served).to eq([])
    end

    it "leaves out a deleted category and keeps the rest" do
      with_pay
      gone = map(preview_category)
      kept = map(preview_category)
      gone.destroy!

      expect(served).to eq([kept.id])
    end

    it "is sorted and names each category once" do
      with_pay
      first = preview_category
      second = preview_category
      map(second)
      map(first)
      map(second)

      expect(served).to eq([first.id, second.id])
    end
  end

  describe "who is asking" do
    it "gives a visitor, a member and a plan member the same open categories" do
      with_pay
      locked = map(preview_category)

      expect(served).to eq([locked.id])

      sign_in(member)
      expect(served).to eq([locked.id])

      plan_group.add(member)
      expect(served).to eq([locked.id])
    end

    it "never sends the id of a category the reader cannot see" do
      with_pay
      open = map(preview_category)
      hidden = map(preview_category)
      hidden.update_columns(read_restricted: true)

      expect(served).to eq([open.id])

      sign_in(member)
      expect(served).to eq([open.id])

      plan_group.add(member)
      expect(served).to eq([open.id, hidden.id])
    end

    it "treats no guardian as a visitor" do
      with_pay
      open = map(preview_category)
      hidden = map(preview_category)
      hidden.update_columns(read_restricted: true)

      built = SysaruApp::ConfigBuilder.build("sysaru")

      expect(built[:membership_notice_categories]).to eq([open.id])
    end

    it "asks the same number of queries for one mapping as for many" do
      with_pay
      map(preview_category)
      reader = -> { Guardian.new(User.find(member.id)) }
      read = -> { SysaruApp::ConfigBuilder.membership_notice_categories(reader.call) }
      read.call
      one = track_sql_queries { read.call }

      5.times { map(preview_category) }
      many = track_sql_queries { expect(read.call.size).to eq(6) }

      expect(many.size).to eq(one.size)
    end
  end

  describe "the etag" do
    it "answers 304 while the list is the same" do
      with_pay
      map(preview_category)
      served
      etag = response.headers["ETag"]

      map(preview_category, mode: "members_only")
      map(category)
      revalidate(etag)

      expect(response.status).to eq(304)
    end

    it "moves when the category's permissions change outside the plugin" do
      with_pay
      locked = map(preview_category)
      expect(served).to eq([locked.id])
      etag = response.headers["ETag"]
      version = PluginStore.get("sysaru_app", "config_version:sysaru")

      permit(locked, { everyone => :full })
      revalidate(etag)

      expect(PluginStore.get("sysaru_app", "config_version:sysaru")).to eq(version)
      expect(response.status).to eq(200)
      expect(response.parsed_body["membership_notice_categories"]).to eq([])
    end

    it "moves when a mapping is applied after it was saved" do
      with_pay
      later = map(category)
      expect(served).to eq([])
      etag = response.headers["ETag"]

      permit(later, { everyone => :readonly, plan_group.id => :full })
      revalidate(etag)

      expect(response.status).to eq(200)
      expect(response.parsed_body["membership_notice_categories"]).to eq([later.id])
    end

    it "differs between readers whose lists differ" do
      with_pay
      hidden = map(preview_category)
      hidden.update_columns(read_restricted: true)
      expect(served).to eq([])
      visitor = response.headers["ETag"]

      plan_group.add(member)
      sign_in(member)
      revalidate(visitor)

      expect(response.status).to eq(200)
      expect(response.parsed_body["membership_notice_categories"]).to eq([hidden.id])
    end
  end

  describe "the admin card" do
    def read_admin
      get "/admin/plugins/sysaru-app/features/flags.json"
    end

    def save(values)
      put "/admin/plugins/sysaru-app/features/flags.json", params: values
    end

    def version
      PluginStore.get("sysaru_app", "config_version:sysaru") || 0
    end

    context "as an admin" do
      before { sign_in(admin) }

      it "reads the switch and whether Pay is on" do
        read_admin
        expect(response.status).to eq(200)
        expect(response.parsed_body["members_notice"]).to eq(true)
        expect(response.parsed_body["pay_on"]).to eq(false)

        with_pay
        SiteSetting.sysaru_app_members_notice = false
        read_admin
        expect(response.parsed_body["members_notice"]).to eq(false)
        expect(response.parsed_body["pay_on"]).to eq(true)
      end

      it "saves the switch off and on again and moves the config version" do
        with_pay
        locked = map(preview_category)
        before_version = version

        save(members_notice: false)

        expect(response.status).to eq(200)
        expect(SiteSetting.sysaru_app_members_notice).to eq(false)
        expect(version).to eq(before_version + 1)
        expect(served).to eq([])

        save(members_notice: true)

        expect(SiteSetting.sysaru_app_members_notice).to eq(true)
        expect(served).to eq([locked.id])
      end

      it "leaves the setting alone when a save does not carry it" do
        SiteSetting.sysaru_app_members_notice = false

        save(membership_in_profiles: true)
        save(watch_list_sync_enabled: true)
        save(video_role_for_posts: false)
        save(home_slider: { style: "card" })
        save(related_topics: { style: "full" })

        expect(response.status).to eq(200)
        expect(SiteSetting.sysaru_app_members_notice).to eq(false)
      end

      it "keeps the two Membership switches apart" do
        save(members_notice: false)
        expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(true)

        save(membership_in_profiles: false)
        save(members_notice: true)

        expect(SiteSetting.sysaru_app_membership_in_profiles).to eq(false)
        expect(SiteSetting.sysaru_app_members_notice).to eq(true)
      end
    end

    it "is refused to a member" do
      sign_in(member)

      read_admin
      expect(response.status).to eq(404)

      save(members_notice: false)
      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_members_notice).to eq(true)
    end

    it "is refused to a visitor" do
      read_admin
      expect(response.status).to eq(404)

      save(members_notice: false)
      expect(response.status).to eq(404)
      expect(SiteSetting.sysaru_app_members_notice).to eq(true)
    end
  end
end
