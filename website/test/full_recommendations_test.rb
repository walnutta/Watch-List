require "test_helper"

class FullRecommendationsTest < ActiveSupport::TestCase
  test "full model uses Hadoop neighbors and includes less popular titles" do
    catalog = MovieCatalog.current
    skip unless catalog.full_model
    picks = FullRecommendations.new(catalog, [Rating.new(movie_id: 2571, half_stars: 9)])
    assert_equal 1240, picks.item_picks.first.movie.id
    assert_in_delta 0.4472136, picks.matches.first.similarity, 0.000001
    assert_in_delta 4.5, picks.item_picks.first.score
    assert_equal 21508, picks.matches.first.profile.label.split.last.to_i
    assert_equal 6, picks.user_picks.size
    # Independent SciPy calculation with four ratings and tied predictions.
    records = { 2571 => 8, 1 => 4, 318 => 10, 50 => 7 }.map do |id, half|
      Rating.new(movie_id: id, half_stars: half)
    end
    mixed = FullRecommendations.new(catalog, records)
    assert_equal [480, 592, 380, 349], mixed.item_picks.map { |pick| pick.movie.id }
    assert_equal [2058, 2009, 1200, 1573, 3994, 4034], mixed.user_picks.map { |pick| pick.movie.id }
    rare = catalog.movies[9000]
    model = FullRecommendations.new(catalog, [Rating.new(movie_id: rare.id, half_stars: 8)])
    assert model.item_picks.none? { |pick| pick.movie.id == rare.id }
    assert model.user_picks.any?
  end
end