Rails.application.routes.draw do
  scope "/api/v1", format: false do
    post "auth/register", to: "users#create"
    get "auth/me", to: "users#me"
    post "auth/login", to: "sessions#create"
    post "auth/refresh", to: "sessions#refresh"
    post "auth/logout", to: "sessions#destroy"

    resources :users, only: %i[index show]

    # Order
    resources :orders

    # Webhook thanh toán (public, xác thực bằng chữ ký HMAC)
    post "webhooks/payment", to: "webhooks/payments#create"
  end
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
