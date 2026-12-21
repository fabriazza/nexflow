Rails.application.routes.draw do
  devise_for :users, controllers: {
    registrations: "users/registrations"
  }

  get "up" => "rails/health#show", as: :rails_health_check

  get "locale/:locale", to: "locales#update", as: :switch_locale

  root "dashboard#index"

  resources :consumptions do
    collection do
      get :monthly_summary
    end
  end

  resources :meters

  resources :tariffs

  resources :ingestion_sources do
    member do
      post :rotate_token
    end
  end

  resources :imports, only: [ :new, :create ] do
    collection do
      post ":token/confirm", action: :confirm, as: :confirm
    end
  end

  namespace :api do
    namespace :v1 do
      post "readings", to: "readings#create"
      get "meters", to: "meters#index"
      post "ingest/:token", to: "ingest#create", as: :ingest
    end
  end
end
