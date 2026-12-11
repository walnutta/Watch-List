Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.force_ssl = true
  config.assume_ssl = true
  config.log_tags = [:request_id]
  config.public_file_server.enabled = true
  config.hosts << URI.parse(ENV["APP_ORIGIN"].presence || ENV.fetch("RENDER_EXTERNAL_URL")).host
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
