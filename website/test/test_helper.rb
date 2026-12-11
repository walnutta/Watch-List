ENV["RAILS_ENV"] ||= "test"
ENV["GOOGLE_CLIENT_ID"] = "test-google-client"
ENV["GOOGLE_CLIENT_SECRET"] = "test-google-secret"

require_relative "../config/environment"
require "rails/test_help"

OmniAuth.config.test_mode = true
