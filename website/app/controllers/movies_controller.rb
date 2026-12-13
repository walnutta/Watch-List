class MoviesController < ApplicationController
  PAGE_SIZE = 30

  before_action :require_user, only: :catalog

  def index
    @catalog = MovieCatalog.current
    @featured = @catalog.movies.first(3)
    return unless current_user

    @ratings = current_user.ratings.order(updated_at: :desc, id: :desc)
    @favorite_genres = favorite_genres
    engine = @catalog.full_model ? FullRecommendations : Recommendations
    @recommendations = engine.new(@catalog, @ratings)
    if @catalog.full_model && params[:viewer].present?
      @viewer = @recommendations.matches.map(&:profile).find { |profile| profile.id.to_s == params[:viewer] }
      if @viewer
        replay = FullRecommendations.new(@catalog, [], replay: @viewer.id)
        @viewer_picks = replay.user_picks.reject { |pick| @ratings.any? { |r| r.movie_id == pick.movie.id } }
      end
    end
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

  private

  def favorite_genres
    genres = @ratings.select { |rating| rating.half_stars >= 8 }.flat_map do |rating|
      @catalog.by_id[rating.movie_id]&.genres || []
    end

    genres
      .reject { |genre| genre.blank? || genre == "(no genres listed)" }
      .tally
      .sort_by { |genre, count| [-count, genre] }
      .first(3)
      .map(&:first)
  end
end
