Rails.application.routes.draw do
  root "movies#index"
  get "/catalog", to: "movies#catalog", as: :catalog
  get "/posters/:movie_id", to: "movie_posters#show", as: :movie_poster, constraints: { movie_id: /\d+/ }
  get "/auth/google_oauth2/callback", to: "sessions#create"
  get "/auth/failure", to: "sessions#failure"
  delete "/session", to: "sessions#destroy", as: :session
  put "/ratings/:movie_id", to: "ratings#update", as: :rating
  delete "/ratings/:movie_id", to: "ratings#destroy"
  get "/up", to: "rails/health#show"
end
