Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      resources :matches, only: %i[index show] do
        resources :events, only: [:index], controller: "match_events"
        resource :stream, only: [:show], controller: "streams"
        resource :simulate, only: [:create], controller: "simulations"
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
