if ENV["GOOGLE_CLIENT_ID"].present? && ENV["GOOGLE_CLIENT_SECRET"].present?
  origin = ENV["APP_ORIGIN"].presence || ENV["RENDER_EXTERNAL_URL"].presence
  OmniAuth.config.full_host = origin if origin
  Rails.application.config.middleware.use OmniAuth::Builder do
    provider :google_oauth2, ENV.fetch("GOOGLE_CLIENT_ID"), ENV.fetch("GOOGLE_CLIENT_SECRET"),
      scope: "openid,email,profile", access_type: "online"
  end
end
