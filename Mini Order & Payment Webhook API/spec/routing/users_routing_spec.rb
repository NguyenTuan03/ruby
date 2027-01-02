require "rails_helper"

RSpec.describe UsersController, type: :routing do
  describe "routing" do
    it "routes to #index" do
      expect(get: "/api/v1/users").to route_to("users#index")
    end

    it "routes to #show" do
      expect(get: "/api/v1/users/1").to route_to("users#show", id: "1")
    end

    it "routes register to #create" do
      expect(post: "/api/v1/auth/register").to route_to("users#create")
    end

    it "routes to #me" do
      expect(get: "/api/v1/auth/me").to route_to("users#me")
    end

    it "does not expose update or destroy" do
      expect(put: "/api/v1/users/1").not_to be_routable
      expect(patch: "/api/v1/users/1").not_to be_routable
      expect(delete: "/api/v1/users/1").not_to be_routable
    end
  end
end
