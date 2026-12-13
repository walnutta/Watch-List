require "test_helper"
require "minitest/mock"

class MovieFlowTest < ActionDispatch::IntegrationTest
  test "public home shows three films and restricts the rating catalog" do
    get root_path
    assert_response :success
    assert_select "title", "watchList"
    assert_select ".feature", 3
    assert_select ".feature .poster img[src^='https://image.tmdb.org/t/p/w500/']", 3
    assert_select "button", "Sign in with Google"
    get catalog_path
    assert_redirected_to root_path
  end

  test "poster routes use verified TMDB artwork for a known title" do
    get movie_poster_path(296)
    assert_redirected_to "https://image.tmdb.org/t/p/w342/d5iIlFn5s0ImszYzBPb8JPIfbXD.jpg"
    get movie_poster_path(999_999)
    assert_response :not_found
  end

  test "dashboard preferences show the three most common genres from highly rated movies" do
    genres = [
      ["Drama", "Comedy", "(no genres listed)"],
      ["Drama", "Action", "Thriller"],
      ["Horror", "Romance"],
      ["Documentary"]
    ]
    entries = genres.each_with_index.map do |labels, index|
      { "id" => index + 1, "title" => "Film #{index + 1} (2000)", "genres" => labels }
    end

    MovieCatalog.stub(:current, MovieCatalog.new({ "movies" => entries })) do
      sign_in("preferences-account")
      get root_path
      assert_select ".preference-list p", "Rate a movie 4 stars or higher to see your favorite genres."

      [8, 10, 7, 2].each_with_index do |half_stars, index|
        put rating_path(index + 1), params: { half_stars: }
      end

      get root_path
      assert_select ".preference-list li", count: 3 do |items|
        assert_equal ["Drama", "Action", "Comedy"], items.map(&:text)
      end
    end
  end

  test "the catalog can show and rate movies beyond the first page" do
    entries = (1..65).map { |id| { "id" => id, "title" => "Film #{id} (2000)", "genres" => ["Drama"] } }
    catalog = MovieCatalog.new({ "movies" => entries })
    MovieCatalog.stub(:current, catalog) do
      sign_in("pagination-account")
      get catalog_path(page: 3)
      assert_select ".catalog-item", 5
      assert_select ".catalog-item h2", "Film 65"
      put rating_path(65), params: { half_stars: 8, page: 3 }
      assert_redirected_to catalog_path(q: "", page: "3")
      assert_equal "Film 65", Rating.find_by!(movie_id: 65).movie_title
    end
  end

  test "Google callback creates a session and ratings are scoped to the signed-in user" do
    sign_in("first-account")
    movie = MovieCatalog.current.movies.first
    put rating_path(movie.id), params: { half_stars: 9 }
    assert_redirected_to catalog_path(q: "")
    get root_path
    assert_select "button", "Sign out"
    assert_select "#rated .mini", 1
    assert_select "#rated .mini-meta span", "4.5/5"
    assert_select "[aria-labelledby=recommend-heading] .mini a", text: movie.title, count: 0

    delete session_path
    assert_equal 303, response.status
    get root_path
    assert_select "button", "Sign in with Google"
    get catalog_path
    assert_redirected_to root_path
    sign_in("second-account")
    delete rating_path(movie.id)
    get root_path
    assert_select "#rated .mini", 0
    assert_equal 1, Rating.count
  end

  test "a matched viewer opens their saved Hadoop neighborhood predictions" do
    skip unless MovieCatalog.current.full_model
    sign_in("viewer-replay")
    put rating_path(2571), params: { half_stars: 9 }
    get root_path(viewer: 21508)
    assert_response :success
    assert_select "#viewer-picks h3", /21508/
    assert_select "#viewer-picks .mini", minimum: 1
    get root_path(viewer: "unknown")
    assert_select "#viewer-picks", count: 0
  end

  private

  def sign_in(uid)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid:, info: { name: "Test Film Fan" }
    )
    post "/auth/google_oauth2"
    assert_response :redirect
    follow_redirect!
    assert_redirected_to root_path
  end
end
