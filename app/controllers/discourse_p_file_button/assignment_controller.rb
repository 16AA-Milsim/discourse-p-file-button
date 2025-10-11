# frozen_string_literal: true

require "uri"

require_dependency "post"
require_dependency File.expand_path("../../../lib/discourse_p_file_button/topic_presenter.rb", __dir__)
require_dependency File.expand_path("../../../lib/discourse_p_file_button/topic_lookup.rb", __dir__)

module ::DiscoursePFileButton
  class AssignmentController < ::Admin::AdminController
    requires_plugin ::DiscoursePFileButton::PLUGIN_NAME

    before_action :ensure_feature_enabled

    def create
      params.require([:user_id, :topic_reference])

      user = User.find_by(id: params[:user_id])
      raise Discourse::NotFound if user.blank?

      lookup = TopicLookup.new(
        target_name: nil,
        root_category_id: SiteSetting.p_file_button_root_category_id,
      )

      topic = resolve_topic(params[:topic_reference])

      if topic.blank? || !lookup.allowed_topic?(topic)
        return render_json_error(
                 I18n.t("discourse_p_file_button.errors.topic_invalid"),
                 status: 422,
               )
      end

      user.custom_fields[::DiscoursePFileButton::USER_FIELD] = topic.id
      user.save_custom_fields

      render_json_dump(topic: TopicPresenter.serialize(topic))
    rescue StandardError => error
      Rails.logger.error(
        "DiscoursePFileButton::AssignmentController#create failed: #{error.class} #{error.message}\n#{error.backtrace&.join("\n")}"
      )
      raise
    end

    def destroy
      params.require(:user_id)

      user = User.find_by(id: params[:user_id])
      raise Discourse::NotFound if user.blank?

      user.custom_fields.delete(::DiscoursePFileButton::USER_FIELD)
      user.save_custom_fields

      render_json_dump(success: true)
    end

    private

    def ensure_feature_enabled
      raise Discourse::NotFound unless SiteSetting.p_file_button_enabled
    end

    def resolve_topic(reference)
      reference = reference.to_s.strip
      return if reference.blank?

      if reference.match?(/\A\d+\z/)
        return Topic.find_by(id: reference.to_i)
      end

      if (topic = topic_from_reference(reference))
        return topic
      end

      digits = reference.scan(/\d+/).map(&:to_i).uniq.sort.reverse
      digits.each do |id|
        topic = Topic.find_by(id: id)
        return topic if topic
      end

      nil
    end

    def topic_from_reference(reference)
      path = parsed_path(reference)
      return if path.blank?

      if (match = path.match(%r{/t/(?:[^/]+/)?(\d+)(?:/|\z)}))
        return Topic.find_by(id: match[1].to_i)
      end

      if (match = path.match(%r{/p/(\d+)(?:/|\z)}))
        post = Post.find_by(id: match[1].to_i)
        return post&.topic
      end

      nil
    end

    def parsed_path(reference)
      uri = URI.parse(reference)
      uri.path.presence
    rescue URI::Error
      reference if reference.start_with?("/")
    end

  end
end
