require "test_helper"

class RecommendationsTest < ActiveSupport::TestCase
  test "item and user picks omit rated titles and viewers need three common movies" do
    entries = (1..5).map { |id| { "id" => id, "title" => "Film #{id} (2000)", "genres" => ["Drama"] } }
    entries[3]["related"] = [{ "id" => 1, "score" => 0.9 }, { "id" => 2, "score" => 0.3 }]
    catalog = MovieCatalog.new({
      "movies" => entries, "profiles" => [
        { "label" => "Comparable viewer", "ratings" => [[1, 5], [2, 3], [3, 4], [4, 4.5]] },
        { "label" => "Low overlap", "ratings" => [[1, 5], [2, 3], [5, 5]] }
      ]
    })
    records = [10, 4, 8].each_with_index.map { |half, index| Rating.new(movie_id: index + 1, half_stars: half) }
    recommendations = Recommendations.new(catalog, records)
    assert_equal [4], recommendations.item_picks.map { |pick| pick.movie.id }
    assert_in_delta 4.25, recommendations.item_picks.first.score
    assert_equal ["Comparable viewer"], recommendations.matches.map { |match| match.profile.label }
    assert_equal [4], recommendations.user_picks.map { |pick| pick.movie.id }
  end
end
