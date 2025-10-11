# frozen_string_literal: true

module ::DiscoursePFileButton
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscoursePFileButton

    config.to_prepare do
      controllers_path =
        File.expand_path("../../app/controllers/discourse_p_file_button/**/*.rb", __dir__)
      Dir.glob(controllers_path).each { |controller| require_dependency controller }

      lib_path = File.expand_path("../../lib/discourse_p_file_button/**/*.rb", __dir__)
      Dir.glob(lib_path).each { |lib_file| require_dependency lib_file }
    end
  end
end

DiscoursePFileButton::Engine.routes.draw do
  get "/lookup" => "lookup#index"
  post "/assign" => "assignment#create"
  delete "/assign" => "assignment#destroy"
end

Discourse::Application.routes.append do
  namespace :admin do
    mount ::DiscoursePFileButton::Engine, at: "/p-file-button"
  end
end
