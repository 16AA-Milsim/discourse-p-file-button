# frozen_string_literal: true

module ::DiscoursePFileButton
  module TopicPresenter
    module_function

    def serialize(topic)
      return if topic.blank?

      {
        id: topic.id,
        title: topic.title,
        url: topic.relative_url,
        category_path: category_path(topic.category),
      }
    end

    def category_path(category)
      return if category.blank?

      parts = []
      current = category

      while current
        parts << current.name
        current = current.parent_category
      end

      parts.reverse.join(" / ")
    end
  end
end
