require "test_helper"

class MovieFlowTest < ActionDispatch::IntegrationTest
  test "public home shows three films and restricts the rating catalog" do
    get root_path
    assert_response :success
    assert_select ".feature", 3
    assert_select "button", "Sign in with Google"
    get catalog_path
    assert_redirected_to root_path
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
