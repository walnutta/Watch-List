require "open3"

class FullRecommendations
  Viewer = Data.define(:id, :label)

  def initialize(catalog, ratings, replay: nil)
    @catalog = catalog
    @ratings = ratings
    @replay = replay
  end

  def matches
    results.fetch("M", []).first(6).map do |id, similarity, shared|
      profile = Viewer.new(id:, label: "MovieLens viewer #{id}")
      Recommendations::Match.new(profile:, similarity:, shared: shared.to_i)
    end
  end

  def item_picks
    picks = predictions("I", 4)
    return picks if picks.any?

    rated = @ratings.map(&:movie_id).to_set
    @catalog.movies.reject { |movie| rated.include?(movie.id) }.first(4).map do |movie|
      Recommendations::Pick.new(movie:, score: nil)
    end
  end

  def user_picks
    predictions("U", 6)
  end

  private

  def predictions(mode, limit)
    # Keep the evaluated score intact. Personalize the ordering of ties.
    favorites = @ratings.select { |r| r.half_stars >= 8 }.flat_map do |r|
      @catalog.by_id[r.movie_id]&.genres || []
    end.tally
    favorites.delete("(no genres listed)")
    ranked = results.fetch(mode, []).sort_by do |id, score, support|
      affinity = @catalog.by_id.fetch(id).genres.sum { |genre| favorites.fetch(genre, 0) }
      [-score, -affinity, -support, id]
    end
    ranked.first(limit).map do |id, score, _|
      Recommendations::Pick.new(movie: @catalog.by_id.fetch(id), score:)
    end
  end

  def results
    return {} if @ratings.empty? && !@replay

    @results ||= begin
      input = @ratings.map { |record| "#{record.movie_id} #{record.half_stars / 2.0}" }.join("\n")
      command = [Rails.root.join("storage/recommend").to_s, Rails.root.join("storage/catalog.bin").to_s]
      command << @replay.to_s if @replay
      output, error, status = Open3.capture3(*command, stdin_data: input)
      raise "MovieLens scoring failed #{error}" unless status.success?

      output.lines.each_with_object({}) do |line, groups|
        type, id, score, support = line.split
        (groups[type] ||= []) << [Integer(id), Float(score), Float(support)]
      end
    end
  end
end