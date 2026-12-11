class MoviesController < ApplicationController
  PAGE_SIZE = 30

  before_action :require_user, only: :catalog

  def index
    @catalog = MovieCatalog.current
    @featured = @catalog.movies.first(3)
    return unless current_user

    @ratings = current_user.ratings.order(updated_at: :desc, id: :desc)
    @highest_rated = @ratings.select { |rating| rating.half_stars >= 8 }.max_by(3, &:half_stars)
    @lowest_rated = @ratings.select { |rating| rating.half_stars <= 5 }.min_by(3, &:half_stars)
    @recommendations = Recommendations.new(@catalog, @ratings)
  end

  def catalog
    @catalog = MovieCatalog.current
    @query = params[:q].to_s.strip.first(80)
    term = @query.downcase
    matches = @catalog.movies.select { |movie| movie.title.downcase.include?(term) }
    @movie_count = matches.length
    @pages = [(@movie_count + PAGE_SIZE - 1) / PAGE_SIZE, 1].max
    @page = (Integer(params[:page].to_s, 10, exception: false) || 1).clamp(1, @pages)
    @movies = matches.slice((@page - 1) * PAGE_SIZE, PAGE_SIZE)
    @ratings = current_user.ratings.where(movie_id: @movies.map(&:id)).index_by(&:movie_id)
  end
end
