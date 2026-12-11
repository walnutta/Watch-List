Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.force_ssl = true
  config.assume_ssl = true
  config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new($stdout))
  config.log_tags = [:request_id]
  config.public_file_server.enabled = true
  public_origin = URI.parse(config.x.app_origin.to_s)
  unless public_origin.is_a?(URI::HTTPS) && public_origin.host
    raise "Set APP_ORIGIN to the public HTTPS origin when RENDER_EXTERNAL_URL is unavailable."
  end
  config.hosts << public_origin.host
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
