class Recommendations
  Pick = Data.define(:movie, :score)
  Match = Data.define(:profile, :similarity, :shared)

  def initialize(catalog, rating_records)
    @catalog = catalog
    @ratings = rating_records.to_h { |rating| [rating.movie_id, rating.half_stars / 2.0] }
    @known = @ratings.select { |id, _| @catalog.by_id.key?(id) }
    @unrated = @catalog.movies.reject { |movie| @ratings.key?(movie.id) }
  end

  def item_picks(limit = 4)
    scores = @unrated.filter_map do |movie|
      neighbors = @known.filter_map do |id, stars|
        similarity = @catalog.similarity(movie.id, id)
        [similarity, stars] if similarity.positive?
      end.max_by(30, &:first)
      next if neighbors.empty?

      weight = neighbors.sum(&:first)
      estimate = neighbors.sum { |similarity, stars| similarity * stars } / weight
      [Pick.new(movie:, score: estimate), weight]
    end
    return @unrated.first(limit).map { |movie| Pick.new(movie:, score: nil) } if scores.empty?

    scores.sort_by { |pick, weight| [-pick.score, -weight, pick.movie.id] }.first(limit).map(&:first)
  end

  def matches(limit = 6)
    @matches ||= begin
      norm = vector_norm(@known)
      @catalog.profiles.filter_map do |profile|
        shared = @known.keys & profile.ratings.keys
        next if shared.length < 3

        dot = shared.sum { |id| @known.fetch(id) * profile.ratings.fetch(id) }
        similarity = dot / (norm * vector_norm(profile.ratings))
        Match.new(profile:, similarity:, shared: shared.length)
      end.sort_by { |match| [-match.similarity, -match.shared, match.profile.label] }
    end
    @matches.first(limit)
  end

  def user_picks(limit = 6)
    viewers = matches(30)
    @unrated.filter_map do |movie|
      votes = viewers.filter_map do |match|
        stars = match.profile.ratings[movie.id]
        [match.similarity, stars] if stars
      end
      next if votes.empty?

      weight = votes.sum(&:first)
      score = votes.sum { |similarity, stars| similarity * stars } / weight
      [Pick.new(movie:, score:), weight]
    end.sort_by { |pick, weight| [-pick.score, -weight, pick.movie.id] }.first(limit).map(&:first)
  end

  private

  def vector_norm(vector)
    Math.sqrt(vector.values.sum { |value| value**2 })
  end
end
