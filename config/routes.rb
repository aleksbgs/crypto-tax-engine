Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      resources :wallets do
        resources :transactions, only: [:index, :create]
        member do
          post :import, to: "transactions#import"
          post :reconcile
        end
      end

      resources :assets, only: [:index, :show] do
        member do
          get :gains
        end
      end

      resources :tax_lots, only: [:index, :show]

      get "portfolio/gains", to: "portfolio#gains"
      get "portfolio/open_positions", to: "portfolio#open_positions"
      post "portfolio/unrealized_gains", to: "portfolio#unrealized_gains"
    end
  end
end
