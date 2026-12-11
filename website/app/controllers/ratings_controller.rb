class RatingsController < ApplicationController
  before_action :require_user

  def update
    movie_id = parse_integer(params[:movie_id])
    movie = MovieCatalog.current.by_id[movie_id]
    stars = parse_integer(params[:half_stars])
    if movie.blank? || stars.blank? || !(1..10).cover?(stars)
      return redirect_to catalog_return_path, alert: "Choose a movie and a valid rating.", status: :see_other
    end

    rating = current_user.ratings.create_or_find_by!(movie_id: movie.id) do |record|
      record.movie_title = movie.title
      record.half_stars = stars
    end
    rating.update!(movie_title: movie.title, half_stars: stars)
    redirect_to catalog_return_path, notice: "Rating saved.", status: :see_other
  end

  def destroy
    movie_id = parse_integer(params[:movie_id])
    current_user.ratings.find_by(movie_id: movie_id)&.destroy!
    redirect_to root_path(anchor: "rated"), notice: "Rating removed.", status: :see_other
  end

  private

  def parse_integer(value)
    Integer(value.to_s, 10, exception: false)
  end

  def catalog_return_path
    catalog_path(q: params[:q].to_s.first(80), page: params[:page].presence)
  end
end
