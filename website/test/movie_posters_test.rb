require "test_helper"
require "minitest/mock"

class MoviePostersTest < ActiveSupport::TestCase
  test "matches an alternate MovieLens title with different accents" do
    movie = MovieCatalog::Movie.new(id: 1_234, title: "Professional, The (a.k.a. Leon)", genres: [], year: "1994")
    results = { "Leon" => [result(1, "Léon", 1994)] }

    assert_equal poster_url, lookup(movie, results)
  end

  test "prefers the matching release year and falls back when a nearby year is unambiguous" do
    movie = MovieCatalog::Movie.new(id: 1_235, title: "Example Film", genres: [], year: "1995")
    nearby = result(1, "Example Film", 1994)
    exact = result(2, "Example Film", 1995, "/exact.jpg")

    assert_equal "https://image.tmdb.org/t/p/w342/exact.jpg", lookup(movie, { movie.title => [nearby, exact] })
    assert_equal poster_url, lookup(movie, { movie.title => [nearby] })
    assert_nil lookup(movie, { movie.title => [nearby, result(3, "Example Film", 1996)] })
    assert_nil lookup(movie, { movie.title => [nearby, result(2, "Example Film", 1995, nil)] })
  end

  private

  def lookup(movie, results)
    Rails.stub(:cache, ActiveSupport::Cache::NullStore.new) do
      MoviePosters.stub(:lookup_enabled?, true) do
        MoviePosters.stub(:search, ->(title) { results.fetch(title, []) }) do
          MoviePosters.url_for(movie)
        end
      end
    end
  end

  def result(id, title, year, path = "/poster.jpg")
    { "id" => id, "title" => title, "release_date" => "#{year}-06-01", "poster_path" => path }
  end

  def poster_url
    "https://image.tmdb.org/t/p/w342/poster.jpg"
  end
end
