require "rails_helper"

RSpec.describe "Auth API", type: :request do
  let(:password) { "secret123" }
  let!(:customer) do
    User.create!(
      email_address: "user@example.com",
      password: password,
      name: "Normal User",
      role: :customer
    )
  end
  let!(:admin) do
    User.create!(
      email_address: "admin@example.com",
      password: password,
      name: "Admin User",
      role: :admin
    )
  end

  describe "POST /api/v1/auth/register" do
    it "registers a new customer and ignores role escalation" do
      post "/api/v1/auth/register", params: {
        email_address: "new@example.com",
        password: password,
        password_confirmation: password,
        name: "New User",
        role: "admin"
      }, as: :json

      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body.dig("user", "email_address")).to eq("new@example.com")
      expect(body.dig("user", "role")).to eq("customer")
    end

    it "returns 409 on duplicate email" do
      post "/api/v1/auth/register", params: {
        email_address: customer.email_address,
        password: password
      }, as: :json

      expect(response).to have_http_status(:conflict)
      expect(JSON.parse(response.body).dig("error", "code")).to eq("EMAIL_TAKEN")
    end

    it "returns 422 on other invalid data" do
      post "/api/v1/auth/register", params: { email_address: "new@example.com", password: "123" }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(JSON.parse(response.body).dig("error", "code")).to eq("VALIDATION_ERROR")
    end
  end

  describe "POST /api/v1/auth/login & GET /api/v1/auth/me" do
    it "logs in, sets HttpOnly refresh cookie, and accesses /me with JWT" do
      post "/api/v1/auth/login", params: {
        email_address: customer.email_address,
        password: password
      }, as: :json

      expect(response).to have_http_status(:ok)
      token = JSON.parse(response.body)["access_token"]
      expect(token).to be_present
      expect(response.headers["Set-Cookie"]).to include("refresh_token=")
      expect(response.headers["Set-Cookie"]).to include("httponly")
      expect(response.headers["Set-Cookie"]).to include("samesite=lax")

      get "/api/v1/auth/me", headers: { "Authorization" => "Bearer #{token}" }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig("user", "id")).to eq(customer.id)
    end

    it "marks the refresh cookie Secure only in production" do
      login_body = { email_address: customer.email_address, password: password }

      post "/api/v1/auth/login", params: login_body, as: :json
      expect(response.headers["Set-Cookie"]).not_to match(/;\s*secure/i)

      allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
      post "/api/v1/auth/login", params: login_body, headers: { "X-Forwarded-Proto" => "https" }, as: :json
      expect(response.headers["Set-Cookie"]).to match(/;\s*secure/i)
    end

    it "returns 401 for missing or expired JWT" do
      get "/api/v1/auth/me"
      expect(response).to have_http_status(:unauthorized)

      expired_token = JwtService.encode({ user_id: customer.id }, exp: 1.minute.ago)
      get "/api/v1/auth/me", headers: { "Authorization" => "Bearer #{expired_token}" }
      expect(response).to have_http_status(:unauthorized)
      body = JSON.parse(response.body)
      expect(body.dig("error", "code")).to eq("UNAUTHORIZED")
      expect(body.dig("error", "message")).to eq("Access token expired")
    end
  end

  describe "POST /api/v1/auth/refresh & reuse detection" do
    it "rotates refresh token and revokes all sessions on reuse" do
      post "/api/v1/auth/login", params: {
        email_address: customer.email_address,
        password: password
      }, as: :json

      first_cookie = response.cookies["refresh_token"]
      first_set_cookie = response.headers["Set-Cookie"]

      post "/api/v1/auth/refresh"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["access_token"]).to be_present
      expect(customer.sessions.active.count).to eq(1)

      # Replay old refresh cookie -> reuse detected -> revokes all active sessions
      post "/api/v1/auth/refresh", headers: { "Cookie" => first_set_cookie.split(";").first }
      expect(response).to have_http_status(:unauthorized)
      body = JSON.parse(response.body)
      expect(body.dig("error", "code")).to eq("UNAUTHORIZED")
      expect(body.dig("error", "message")).to eq("Refresh token reuse detected")
      expect(customer.sessions.active.count).to eq(0)
    end
  end

  describe "POST /api/v1/auth/logout" do
    it "revokes session and clears refresh cookie without an access token" do
      post "/api/v1/auth/login", params: {
        email_address: customer.email_address,
        password: password
      }, as: :json

      post "/api/v1/auth/logout"
      expect(response).to have_http_status(:no_content)
      expect(customer.sessions.active.count).to eq(0)
    end
  end

  describe "RBAC on GET /api/v1/users" do
    it "returns 403 for customer and 200 for admin" do
      customer_token = JwtService.encode({ user_id: customer.id, role: customer.role })
      get "/api/v1/users", headers: { "Authorization" => "Bearer #{customer_token}" }
      expect(response).to have_http_status(:forbidden)

      admin_token = JwtService.encode({ user_id: admin.id, role: admin.role })
      get "/api/v1/users", headers: { "Authorization" => "Bearer #{admin_token}" }
      expect(response).to have_http_status(:ok)
    end
  end
end
