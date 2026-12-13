require "base64"
require "json"
require "zlib"

class MovieCatalog
  Movie = Data.define(:id, :title, :genres, :year)
  Profile = Data.define(:label, :ratings)

  attr_reader :full_model, :movies, :by_id, :profiles

  def self.current
    @catalog ||= begin
      paths = [
        ENV["MOVIELENS_CATALOG_PATH"].presence,
        "/etc/secrets/catalog.json.gz.b64",
        "/etc/secrets/catalog.json",
        Rails.root.join("storage/catalog.json").to_s
      ].compact.uniq
      candidates = paths.filter_map { |path| read_catalog(path) if File.file?(path) }
      data = candidates.max_by { |catalog| [catalog["hadoop_top30"] ? 2 : (catalog["full_model"] ? 1 : 0), catalog.fetch("movies").length] }
      if data
        new(data)
      else
        new(JSON.parse(Rails.root.join("db/starter_catalog.json").read), sample: true)
      end
    end
  end

  def self.read_catalog(path)
    contents = File.binread(path)
    if path.end_with?(".json.gz.b64")
      contents = Zlib.gunzip(Base64.strict_decode64(contents.delete(" \t\r\n")))
    end
    data = JSON.parse(contents)
    return data if data.is_a?(Hash) && data["movies"].is_a?(Array) && data["movies"].any?

    Rails.logger.warn("Ignoring MovieLens catalog #{File.basename(path)} with no movies")
    nil
  rescue JSON::ParserError, Zlib::Error, ArgumentError => error
    Rails.logger.warn("Ignoring unreadable MovieLens catalog #{File.basename(path)} (#{error.class})")
    nil
  end
  private_class_method :read_catalog

  def initialize(data, sample: false)
    @sample = sample
    @full_model = data["hadoop_top30"] && Rails.root.join("storage/catalog.bin").file? &&
      Rails.root.join("storage/recommend").executable?
    @movies = data.fetch("movies").map do |entry|
      title = entry.fetch("title")
      year = title[/\((\d{4})\)\z/, 1]
      title = title.sub(/\s*\(\d{4}\)\z/, "")
      title = title.sub(/\A(.+), (The|A|An)\z/, '\2 \1')
      Movie.new(id: entry.fetch("id"), title:, genres: entry.fetch("genres"), year:)
    end
    @by_id = movies.index_by(&:id)
    @similarities = {}
    data.fetch("movies").each do |entry|
      entry.fetch("related", []).each do |neighbor|
        key = [entry.fetch("id"), neighbor.fetch("id")].sort
        @similarities[key] = [@similarities.fetch(key, 0), neighbor.fetch("score")].max
      end
    end
    @profiles = data.fetch("profiles", []).map do |profile|
      Profile.new(label: profile.fetch("label"), ratings: profile.fetch("ratings").to_h)
    end
  end

  def sample?
    @sample
  end

  def similarity(first, second)
    @similarities.fetch([first, second].sort, 0)
  end
end
