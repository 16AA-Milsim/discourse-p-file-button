# frozen_string_literal: true

require "rails_helper"

RSpec.describe "DiscoursePFileButton::LookupController", type: :request do
  fab!(:admin)
  fab!(:user) { Fabricate(:user, username: "TargetUser", name: "Target Name") }
  fab!(:root_category, :category)
  fab!(:subcategory) { Fabricate(:category, parent_category: root_category) }
  fab!(:other_category, :category)

  let(:lookup_path) { "/admin/p-file-button/lookup.json" }

  before do
    SiteSetting.p_file_button_enabled = true
    SiteSetting.p_file_button_root_category_id = root_category.id
    SiteSetting.p_file_button_name_source = "username"
    sign_in(admin)
  end

  def perform_lookup(user_id = user.id)
    get lookup_path, params: { user_id: user_id }
  end

  it "finds topics in the root category and all descendants" do
    match_one = Fabricate(:topic, category: root_category, title: "targetuser")
    match_two = Fabricate(:topic, category: subcategory, title: "TargetUser")
    Fabricate(:topic, category: other_category, title: "TargetUser")

    perform_lookup

    expect(response.status).to eq(200)

    body = response.parsed_body
    matches_by_id = body["matches"].index_by { |m| m["id"] }

    expect(body["target"]).to eq("TargetUser")
    expect(body["matches"].map { |m| m["id"] }).to contain_exactly(match_one.id, match_two.id)
    expect(body["truncated"]).to eq(false)
    expect(body["suggested"]).to eq(false)
    expect(matches_by_id[match_one.id]["category_path"]).to eq(root_category.name)
    expect(matches_by_id[match_two.id]["category_path"]).to eq(
      "#{root_category.name} / #{subcategory.name}",
    )
  end

  it "respects the maximum results setting and reports truncation" do
    SiteSetting.p_file_button_max_results = 1
    Fabricate(:topic, category: root_category, title: "TargetUser")
    Fabricate(:topic, category: root_category, title: "TargetUser")

    perform_lookup

    expect(response.status).to eq(200)

    body = response.parsed_body
    expect(body["matches"].size).to eq(1)
    expect(body["truncated"]).to eq(true)
    expect(body["limit"]).to eq(1)
  end

  it "returns an error when the resolved target name is blank" do
    SiteSetting.p_file_button_name_source = "full_name"
    user.update!(name: "")

    perform_lookup

    expect(response.status).to eq(422)
    expect(response.parsed_body["errors"]).to include(
      I18n.t("discourse_p_file_button.errors.target_blank"),
    )
  end

  it "returns an error when the root category is not configured" do
    SiteSetting.p_file_button_root_category_id = nil

    perform_lookup

    expect(response.status).to eq(422)
    expect(response.parsed_body["errors"]).to include(
      I18n.t("discourse_p_file_button.errors.category_missing"),
    )
  end

  it "returns 404 when the feature is disabled" do
    SiteSetting.p_file_button_enabled = false

    perform_lookup

    expect(response.status).to eq(404)
  end

  it "uses a custom user field when configured" do
    custom_field = Fabricate(:user_field)
    SiteSetting.p_file_button_name_source = "user_field"
    SiteSetting.p_file_button_user_field_id = custom_field.id

    user.custom_fields["#{User::USER_FIELD_PREFIX}#{custom_field.id}"] = "Field Match"
    user.save_custom_fields

    matching_topic = Fabricate(:topic, category: root_category, title: "field match")

    perform_lookup

    expect(response.status).to eq(200)
    expect(response.parsed_body["matches"].map { |m| m["id"] }).to contain_exactly(
      matching_topic.id,
    )
    expect(response.parsed_body["suggested"]).to eq(false)
  end

  it "suggests similar topics when no exact matches exist" do
    SiteSetting.p_file_button_name_source = "full_name"
    user.update!(name: "Frederiksen")

    match_one = Fabricate(:topic, category: root_category, title: "Frederiksen_2")
    match_two = Fabricate(:topic, category: root_category, title: "Frederiksen, Daniel")
    match_three = Fabricate(:topic, category: root_category, title: "Frederiks")

    perform_lookup

    expect(response.status).to eq(200)

    body = response.parsed_body
    ids = body["matches"].map { |m| m["id"] }

    expect(body["suggested"]).to eq(true)
    expect(ids).to include(match_one.id, match_two.id, match_three.id)
  end

  it "returns the stored topic when one is assigned" do
    stored_topic = Fabricate(:topic, category: subcategory, title: "Irrelevant")
    user.custom_fields[::DiscoursePFileButton::USER_FIELD] = stored_topic.id
    user.save_custom_fields

    perform_lookup

    expect(response.status).to eq(200)
    stored = response.parsed_body["stored_topic"]
    expect(stored["id"]).to eq(stored_topic.id)
    expect(stored["category_path"]).to eq("#{root_category.name} / #{subcategory.name}")
  end

  it "clears stored topics that fall outside of the configured category" do
    topic = Fabricate(:topic, category: other_category)
    user.custom_fields[::DiscoursePFileButton::USER_FIELD] = topic.id
    user.save_custom_fields

    perform_lookup

    expect(response.status).to eq(200)
    expect(response.parsed_body["stored_topic"]).to be_nil
    expect(user.reload.custom_fields.key?(::DiscoursePFileButton::USER_FIELD)).to eq(false)
  end

  describe "assignment" do
    let(:assign_path) { "/admin/p-file-button/assign.json" }

    it "assigns a topic by id" do
      topic = Fabricate(:topic, category: subcategory)

      post assign_path,
           params: {
             user_id: user.id,
             topic_reference: topic.id,
           }

      expect(response.status).to eq(200)
      expect(user.reload.custom_fields[::DiscoursePFileButton::USER_FIELD]).to eq(topic.id)
      expect(response.parsed_body["topic"]["id"]).to eq(topic.id)
    end

    it "assigns a topic by url" do
      topic = Fabricate(:topic, category: subcategory)

      post assign_path,
           params: {
             user_id: user.id,
             topic_reference: "#{topic.relative_url}",
           }

      expect(response.status).to eq(200)
      expect(user.reload.custom_fields[::DiscoursePFileButton::USER_FIELD]).to eq(topic.id)
    end

    it "assigns a topic by a full topic url with post number" do
      topic = Fabricate(:topic, category: subcategory)

      post assign_path,
           params: {
             user_id: user.id,
             topic_reference: "#{Discourse.base_url}#{topic.relative_url}/1",
           }

      expect(response.status).to eq(200)
      expect(user.reload.custom_fields[::DiscoursePFileButton::USER_FIELD]).to eq(topic.id)
    end

    it "rejects topics outside of the configured category" do
      topic = Fabricate(:topic, category: other_category)

      post assign_path,
           params: {
             user_id: user.id,
             topic_reference: topic.id,
           }

      expect(response.status).to eq(422)
      expect(user.reload.custom_fields.key?(::DiscoursePFileButton::USER_FIELD)).to eq(false)
    end

    it "clears an assignment" do
      topic = Fabricate(:topic, category: subcategory)
      user.custom_fields[::DiscoursePFileButton::USER_FIELD] = topic.id
      user.save_custom_fields

      delete assign_path, params: { user_id: user.id }

      expect(response.status).to eq(200)
      expect(user.reload.custom_fields.key?(::DiscoursePFileButton::USER_FIELD)).to eq(false)
    end
  end
end
