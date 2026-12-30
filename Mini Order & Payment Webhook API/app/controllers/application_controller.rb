class ApplicationController < ActionController::API
  include Authentication
  include ActionController::Cookies
  include Pundit::Authorization

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  def pundit_user = Current.user

  def user_not_authorized
    render json: { error: "Forbidden" }, status: :forbidden
  end
end
