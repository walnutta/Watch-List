require_relative "../config/environment"
require "cgi"
require "fileutils"
require "uri"

target = Pathname(ARGV.fetch(0))
request = Rack::MockRequest.env_for("http://localhost/", "HTTP_HOST" => "localhost")
status, _, body = Rails.application.call(request)
abort "The landing page returned HTTP #{status}" unless status == 200
html = +""
body.each { |chunk| html << chunk }
body.close if body.respond_to?(:close)

html = html.gsub(/<meta name="csrf-[^>]*>\s*/, "")
  .gsub('href="/styles.css"', 'href="./styles.css"')
  .gsub('href="/"', 'href="./"')
button = /<button class="button quiet" disabled[^>]*>Google sign-in unavailable<\/button>/
if ENV["RAILS_APP_URL"].present?
  url = URI.parse(ENV.fetch("RAILS_APP_URL"))
  abort "RAILS_APP_URL must be an HTTPS application URL" unless url.is_a?(URI::HTTPS) && url.host && !url.userinfo
  href = CGI.escapeHTML(url.to_s)
  html.sub!(button, %(<a class="button primary" href="#{href}">Open app</a>))
else
  html.sub!(button, "")
end

FileUtils.mkdir_p(target)
target.join("index.html").write(html)
target.join("styles.css").write(Rails.public_path.join("styles.css").read.gsub('url("/', 'url("./'))
FileUtils.cp(Rails.public_path.join("film-stills.webp"), target)
