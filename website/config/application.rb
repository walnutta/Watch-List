require_relative "boot"
require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "rails/test_unit/railtie"
Bundler.require(*Rails.groups)

module Afterframe
  class Application < Rails::Application
    config.load_defaults 7.2
    config.x.app_origin = ENV["APP_ORIGIN"].presence || ENV["RENDER_EXTERNAL_URL"].presence
    config.active_record.schema_format = :ruby
    config.session_store :cookie_store, key: "_afterframe", httponly: true,
      secure: Rails.env.production?, same_site: :lax
  end
end
