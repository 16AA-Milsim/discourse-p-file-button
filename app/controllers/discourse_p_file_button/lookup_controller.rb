# frozen_string_literal: true

require_dependency File.expand_path("../../../lib/discourse_p_file_button/topic_lookup.rb", __dir__)
require_dependency File.expand_path("../../../lib/discourse_p_file_button/topic_presenter.rb", __dir__)

module ::DiscoursePFileButton
  class LookupController < ::Admin::AdminController
    requires_plugin ::DiscoursePFileButton::PLUGIN_NAME

    before_action :ensure_feature_enabled

    def index
      params.require(:user_id)

      user = User.find_by(id: params[:user_id].to_i)
      raise Discourse::NotFound if user.blank?

      target_name = resolve_target_name(user)
      if target_name.blank?
        return render_json_error(I18n.t("discourse_p_file_button.errors.target_blank"), status: 422)
      end

      if SiteSetting.p_file_button_root_category_id.blank?
        return(
          render_json_error(I18n.t("discourse_p_file_button.errors.category_missing"), status: 422)
        )
      end

      lookup =
        TopicLookup.new(
          target_name: target_name,
          root_category_id: SiteSetting.p_file_button_root_category_id,
        )

      stored_topic = load_stored_topic(user, lookup)

      limit = SiteSetting.p_file_button_max_results

      exact_topics =
        lookup
          .exact_matches
          .includes(category: { parent_category: :parent_category })
          .limit(limit + 1)
          .to_a

      suggested = false

      topics = exact_topics

      if topics.blank?
        topics =
          lookup
            .suggested_matches
            .includes(category: { parent_category: :parent_category })
            .limit(limit + 1)
            .to_a

        suggested = topics.present?
      end

      truncated = topics.length > limit
      topics = topics.first(limit)

      render_json_dump(
        target: target_name,
        matches: topics.map { |topic| TopicPresenter.serialize(topic) },
        truncated: truncated,
        limit: limit,
        stored_topic: stored_topic && TopicPresenter.serialize(stored_topic),
        suggested: suggested,
      )
    end

    private

    def ensure_feature_enabled
      raise Discourse::NotFound unless SiteSetting.p_file_button_enabled
    end

    def resolve_target_name(user)
      case SiteSetting.p_file_button_name_source
      when "username"
        user.username
      when "full_name"
        user.name
      when "user_field"
        field_id = SiteSetting.p_file_button_user_field_id
        return if field_id.blank?

        user.custom_fields["#{User::USER_FIELD_PREFIX}#{field_id}"]
      else
        user.username
      end
    end

    def load_stored_topic(user, lookup)
      topic_id = user.custom_fields[::DiscoursePFileButton::USER_FIELD]
      return if topic_id.blank?

      topic =
        Topic
          .includes(category: { parent_category: :parent_category })
          .find_by(id: topic_id)

      unless lookup.allowed_topic?(topic)
        user.custom_fields.delete(::DiscoursePFileButton::USER_FIELD)
        user.save_custom_fields
        return
      end

      topic
    end

  end
end
