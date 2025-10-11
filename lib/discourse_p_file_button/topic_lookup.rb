# frozen_string_literal: true

module ::DiscoursePFileButton
  class TopicLookup
    attr_reader :target_name, :root_category_id

    def initialize(target_name:, root_category_id:)
      @target_name = target_name&.strip
      @root_category_id = root_category_id.presence
    end

    def matches
      return Topic.none if target_name.blank?

      Topic
        .where(category_id: category_ids)
        .where(deleted_at: nil)
        .where(archetype: Archetype.default)
        .where("LOWER(topics.title) = ?", normalized_target_name)
    end

    def allowed_topic?(topic)
      return false if topic.blank?
      return false if category_ids.blank?

      category_ids.include?(topic.category_id)
    end

    private

    def normalized_target_name
      @normalized_target_name ||= target_name.downcase
    end

    def category_ids
      @category_ids ||= compute_category_ids
    end

    def compute_category_ids
      return [] if root_category_id.blank?

      root_category = Category.find_by(id: root_category_id)
      return [] if root_category.blank?

      Category.subcategory_ids(root_category.id)
    end
  end
end
