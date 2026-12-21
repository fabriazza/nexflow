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
end
