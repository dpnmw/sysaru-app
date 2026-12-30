# frozen_string_literal: true

require "rails_helper"

describe "Reactions on topic lists" do
  fab!(:author, :user)
  fab!(:member, :user)
  fab!(:other, :user)
  fab!(:topic) { Fabricate(:topic, user: author) }
  fab!(:first_post) { Fabricate(:post, topic: topic, user: author) }

  before do
    SiteSetting.sysaru_app_enabled = true
    SiteSetting.discourse_reactions_enabled = true
    SiteSetting.discourse_reactions_enabled_reactions = "otter|+1|tada"
    SiteSetting.discourse_reactions_like_icon = "heart"
  end

  def topics
    get "/latest.json"
    expect(response.status).to eq(200)
    response.parsed_body["topic_list"]["topics"]
  end

  def listed
    topics.find { |entry| entry["id"] == topic.id }
  end

  def react(user, post: first_post, value: "otter")
    reaction =
      DiscourseReactions::Reaction.find_by(post: post, reaction_value: value) ||
        Fabricate(:reaction, post: post, reaction_value: value)
    Fabricate(:reaction_user, reaction: reaction, user: user, post: post)
  end

  def like(user, post: first_post)
    Fabricate(
      :post_action,
      post: post,
      user: user,
      post_action_type_id: PostActionType::LIKE_POST_ACTION_ID,
    )
  end

  it "sends them when the app and reactions are both on" do
    expect(listed).to have_key("op_reactions_data")
  end

  it "sends nothing when the app is off" do
    SiteSetting.sysaru_app_enabled = false

    expect(listed).not_to have_key("op_reactions_data")
  end

  it "sends nothing when reactions are off" do
    SiteSetting.discourse_reactions_enabled = false

    expect(listed).not_to have_key("op_reactions_data")
  end

  it "follows a change of either setting on the next request" do
    SiteSetting.sysaru_app_enabled = false
    expect(listed).not_to have_key("op_reactions_data")

    SiteSetting.sysaru_app_enabled = true
    expect(listed).to have_key("op_reactions_data")

    SiteSetting.discourse_reactions_enabled = false
    expect(listed).not_to have_key("op_reactions_data")

    SiteSetting.discourse_reactions_enabled = true
    expect(listed).to have_key("op_reactions_data")
  end

  it "stays off on a forum without the reactions plugin" do
    allow(SiteSetting).to receive(:respond_to?).and_call_original
    allow(SiteSetting).to receive(:respond_to?).with(:discourse_reactions_enabled).and_return(false)

    expect(SysaruApp::TopicListReactions.enabled?).to eq(false)
  end

  it "leaves suggested topics as they were" do
    other_topic = Fabricate(:topic, user: author)
    Fabricate(:post, topic: other_topic, user: author)

    get "/t/#{other_topic.slug}/#{other_topic.id}.json"

    suggested = response.parsed_body["suggested_topics"]
    expect(suggested.map { |entry| entry["id"] }).to include(topic.id)
    expect(suggested).to all(satisfy { |entry| !entry.key?("op_reactions_data") })
  end

  it "tells a member which reaction is theirs" do
    react(member)
    sign_in(member)

    data = listed["op_reactions_data"]

    expect(data["id"]).to eq(first_post.id)
    expect(data["yours"]).to eq(false)
    expect(data["reactions"]).to eq([{ "id" => "otter", "type" => "emoji", "count" => 1 }])
    expect(data["reaction_users_count"]).to eq(1)
    expect(data["current_user_reaction"]).to eq(
      { "id" => "otter", "type" => "emoji", "can_undo" => true },
    )
  end

  it "gives a visitor the counts and no reaction of their own" do
    react(member)

    data = listed["op_reactions_data"]

    expect(data["reactions"]).to eq([{ "id" => "otter", "type" => "emoji", "count" => 1 }])
    expect(data["reaction_users_count"]).to eq(1)
    expect(data["current_user_reaction"]).to be_nil
    expect(data["current_user_used_main_reaction"]).to eq(false)
  end

  it "shows a plain like as the forum's like reaction" do
    like(member)

    data = listed["op_reactions_data"]

    expect(data["reactions"]).to eq([{ "id" => "heart", "type" => "emoji", "count" => 1 }])
    expect(data["reaction_users_count"]).to eq(1)

    sign_in(member)
    data = listed["op_reactions_data"]

    expect(data["current_user_reaction"]).to eq(
      { "id" => "heart", "type" => "emoji", "can_undo" => true },
    )
    expect(data["current_user_used_main_reaction"]).to eq(true)
  end

  it "asks the database no more often for more topics" do
    add_topics = ->(count) do
      count.times do
        post = Fabricate(:post, topic: Fabricate(:topic, user: author), user: author)
        react(other, post: post)
        react(member, post: post, value: "tada")
        like(Fabricate(:user), post: post)
      end
    end
    queries = -> do
      topics
      track_sql_queries { topics }.size
    end

    sign_in(member)
    add_topics.call(3)
    few = queries.call
    add_topics.call(20)

    expect(topics.size).to eq(24)
    expect(queries.call).to eq(few)
  end
end
