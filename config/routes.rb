require 'sidekiq/web'
Rails.application.routes.draw do
  root "api/v1/admin/tenants#index"
  namespace :api do
    namespace :v1 do
      post "/webhook", to: "webhooks#receive"
      get "/webhook", to: "webhooks#verify"

      namespace :admin do
        resources :tenants
      end
    end
  end

  mount Sidekiq::Web => "/sidekiq"
end
