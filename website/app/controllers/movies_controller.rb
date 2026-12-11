class MoviesController < ApplicationController
  before_action :require_user, only: :catalog

  def index
    @catalog = MovieCatalog.current
    @featured = @catalog.movies.first(3)
    return unless current_user

    @ratings = current_user.ratings.order(updated_at: :desc, id: :desc)
    @recommendations = Recommendations.new(@catalog, @ratings)
  end

  def catalog
    @query = params[:q].to_s.strip.first(80)
    @movies = MovieCatalog.current.movies.filter { |movie| movie.title.downcase.include?(@query.downcase) }
    @ratings = current_user.ratings.index_by(&:movie_id)
  end
end
