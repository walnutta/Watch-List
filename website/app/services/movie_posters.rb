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

    path = Rails.cache.fetch(["tmdb-poster-v2", movie.id, movie.title, movie.year], expires_in: 3.days) do
      lookup(movie)
    end
    image_url(path, "w342") if path
  rescue LookupError, JSON::ParserError, IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError
    nil
  end

  def self.lookup(movie)
    titles = search_titles(movie.title)
    normalized_titles = titles.map { |title| normalized_title(title) }
    nearby = {}
    year = movie.year.to_i

    titles.each do |title|
      search(title).each do |result|
        names = result.values_at("title", "original_title").map { |name| normalized_title(name) }
        next if (names & normalized_titles).empty?

        date = result["release_date"].to_s
        next unless date.match?(/\A\d{4}-/)

        release_year = date[0, 4].to_i
        path = result["poster_path"]
        path = nil unless path.to_s.match?(/\A\/[A-Za-z0-9_-]+\.(?:jpg|jpeg|png)\z/)
        return path if release_year == year && path
        nearby[result.fetch("id")] = [release_year, path] if (release_year - year).abs <= 1
      end
    end

    return unless nearby.one?

    release_year, path = nearby.values.first
    path if release_year != year
  end

  def self.search_titles(title)
    match = title.match(/\A(.+?)\s+\(([^()]+)\)\z/)
    return [title] unless match

    main, alternate = match.captures
    matched_alias = alternate.sub!(/\Aa\.k\.a\.\s*/i, "")
    titles = [main, alternate]
    titles.unshift(title) unless matched_alias
    titles.map { |name| name.sub(/\A(.+), (The|A|An)\z/i, '\2 \1') }.uniq
  end

  def self.search(title)
    uri = URI("https://api.themoviedb.org/3/search/movie")
    uri.query = URI.encode_www_form(query: title, include_adult: false)
    request = Net::HTTP::Get.new(uri)
    request["Authorization"] = "Bearer #{ENV.fetch('TMDB_READ_TOKEN')}"
    request["Accept"] = "application/json"
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 2, read_timeout: 2, max_retries: 0) do |http|
      http.request(request)
    end
    raise LookupError unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body).fetch("results")
  end

  def self.normalized_title(title)
    title.to_s.unicode_normalize(:nfkd).downcase.gsub(/[\p{Mn}'’]/, "").gsub(/[^\p{Alnum}]+/, " ").strip
  end

  def self.image_url(path, size)
    "https://image.tmdb.org/t/p/#{size}#{path}"
  end

  private_class_method :lookup, :search_titles, :search, :normalized_title, :image_url
end
