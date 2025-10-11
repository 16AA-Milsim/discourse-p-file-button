# frozen_string_literal: true

# name: discourse-p-file-button
# about: Adds an admin-only P-File button on user pages that links to matching topics
# version: 0.1
# authors: Codex & Darojax
# url: https://github.com/discourse/discourse-p-file-button

enabled_site_setting :p_file_button_enabled

register_asset "stylesheets/p-file-button.scss", :admin

after_initialize do
  module ::DiscoursePFileButton
    PLUGIN_NAME = "discourse-p-file-button"
    USER_FIELD = "p_file_topic_id"
  end

  require_relative "lib/discourse_p_file_button/engine"
  require_relative "app/controllers/discourse_p_file_button/lookup_controller"
  require_relative "app/controllers/discourse_p_file_button/assignment_controller"
end
