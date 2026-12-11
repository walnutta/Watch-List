require "json"

class MovieCatalog
  Movie = Data.define(:id, :title, :genres, :year)
  Profile = Data.define(:label, :ratings)

  attr_reader :movies, :by_id, :profiles

  def self.current
    @catalog ||= begin
      paths = [ENV["MOVIELENS_CATALOG_PATH"].presence, Rails.root.join("storage/catalog.json")].compact.uniq
      candidates = paths.select { |path| File.file?(path) }.map { |path| JSON.parse(File.read(path)) }
      data = candidates.max_by { |catalog| catalog.fetch("movies").length }
      data ||= JSON.parse(Rails.root.join("db/starter_catalog.json").read)
      new(data)
    end
  end

  def initialize(data)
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

  def similarity(first, second)
    @similarities.fetch([first, second].sort, 0)
  end
end
