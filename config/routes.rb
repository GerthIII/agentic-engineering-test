Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[new create]
  resources :notes, only: %i[index create edit update destroy] do
    member do
      post :pin
      post :unpin
      post :archive
      post :unarchive
      post :restore
      delete :destroy_permanently
    end
    scope module: :notes do
      resources :tasks, only: :update
    end
  end

  get    "/archive" => "notes#archived", as: :archive
  get    "/trash"   => "notes#trashed",  as: :trash
  delete "/trash"   => "notes#empty_trash", as: :empty_trash

  get "/labels/:name", to: "labels#show", as: :label, constraints: { name: %r{[^/]+} }
  get "/search",       to: "searches#show", as: :search

  resource :settings, only: :show do
    member do
      patch :theme
      patch :password
      get :export
      delete :destroy_account
    end
  end

  namespace :settings do
    resources :labels, only: %i[index update destroy], param: :name,
              constraints: { name: %r{[^/]+} }
  end

  get "/sign_up" => "registrations#new", as: :sign_up
  get "/sign_in" => "sessions#new", as: :sign_in

  if Rails.env.development?
    mount LetterOpenerWeb::Engine, at: "/letter_opener"
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "notes#index"
end
