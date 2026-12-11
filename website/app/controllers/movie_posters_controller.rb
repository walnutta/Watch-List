class MoviePostersController < ApplicationController
  skip_before_action :prevent_account_page_caching

  def show
    id = Integer(params[:movie_id], 10, exception: false)
    movie = MovieCatalog.current.by_id[id]
    return head :not_found unless movie

    url = MoviePosters.url_for(movie)
    return head :not_found unless url

    expires_in 1.day, public: true
    redirect_to url, allow_other_host: true
  end
end
