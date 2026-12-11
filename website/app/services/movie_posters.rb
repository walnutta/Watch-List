require "json"
require "net/http"

class MoviePosters
  PINNED = {
    1 => "/uXDfjJbdP4ijW5hWSBrPrlKpxab.jpg",
    110 => "/or1gBugydmjToAEq7OZY0owwFk.jpg",
    260 => "/6FfCtAuVAW8XJjZ7eWeLibRLWTw.jpg",
    296 => "/d5iIlFn5s0ImszYzBPb8JPIfbXD.jpg",
    318 => "/9cqNxx0GxF0bflZmeSMuL5tnGzr.jpg",
    356 => "/arw2vcBveWOVZr6pxd9XTd1TdQa.jpg",
    480 => "/oU7Oq2kFAAlGqbU4VoAE36g4hoI.jpg",
    589 => "/5M0j0B18abtBI5gi2RhfjjurTqb.jpg",
    593 => "/rplLJ2hPcOQmkFhTqUte0MkEaO2.jpg"
  }.freeze
  class LookupError < StandardError; end

  def self.lookup_enabled?
    ENV["TMDB_READ_TOKEN"].present?
  end

  def self.pinned_url(movie, featured: false)
    return unless movie && PINNED.key?(movie.id)

    image_url(PINNED.fetch(movie.id), featured ? "w500" : "w342")
  end

  def self.url_for(movie)
    pinned = pinned_url(movie)
    return pinned if pinned
    return unless lookup_enabled? && movie.year.present?

    path = Rails.cache.fetch(["tmdb-poster", movie.id, movie.title, movie.year], expires_in: 3.days) do
      lookup(movie)
    end
    image_url(path, "w342") if path
  rescue LookupError, JSON::ParserError, IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError
    nil
  end

  def self.lookup(movie)
    title = movie.title.sub(/\s*\(a\.k\.a\..*\)\z/i, "")
    uri = URI("https://api.themoviedb.org/3/search/movie")
    uri.query = URI.encode_www_form(query: title, primary_release_year: movie.year, include_adult: false)
    request = Net::HTTP::Get.new(uri)
    request["Authorization"] = "Bearer #{ENV.fetch('TMDB_READ_TOKEN')}"
    request["Accept"] = "application/json"
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 2, read_timeout: 2, max_retries: 0) do |http|
      http.request(request)
    end
    raise LookupError unless response.is_a?(Net::HTTPSuccess)

    wanted = normalized_title(title)
    JSON.parse(response.body).fetch("results").find do |result|
      result["release_date"].to_s.start_with?("#{movie.year}-") &&
        [result["title"], result["original_title"]].any? { |name| normalized_title(name) == wanted } &&
        result["poster_path"].to_s.match?(/\A\/[A-Za-z0-9_-]+\.(?:jpg|jpeg|png)\z/)
    end&.fetch("poster_path")
  end

  def self.normalized_title(title)
    title.to_s.unicode_normalize(:nfkc).downcase.gsub(/[^\p{Alnum}]+/, " ").strip
  end

  def self.image_url(path, size)
    "https://image.tmdb.org/t/p/#{size}#{path}"
  end

  private_class_method :lookup, :normalized_title, :image_url
end
