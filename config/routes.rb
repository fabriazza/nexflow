Rails.application.routes.draw do
  devise_for :users, controllers: {
    registrations: "users/registrations"
  }

  get "up" => "rails/health#show", as: :rails_health_check

  get "locale/:locale", to: "locales#update", as: :switch_locale

  root "dashboard#index"

  get "settings", to: "settings#show", as: :settings
  patch "settings", to: "settings#update"
  post "settings/rotate_monitor_token", to: "settings#rotate_monitor_token", as: :rotate_monitor_token

  get "monitor/:token", to: "monitors#show", as: :monitor
  get "monitor/:token/data", to: "monitors#data", as: :monitor_data, defaults: { format: :json }
  get "monitor/:token/manifest", to: "monitors#manifest", as: :monitor_manifest, defaults: { format: :json }

  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest, defaults: { format: :json }
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }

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
