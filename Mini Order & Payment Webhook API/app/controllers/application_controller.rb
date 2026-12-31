class ApplicationController < ActionController::API
  include Authentication
  include ActionController::Cookies
  include Pundit::Authorization
  include ErrorHandler

  private

  def pundit_user = Current.user
end
