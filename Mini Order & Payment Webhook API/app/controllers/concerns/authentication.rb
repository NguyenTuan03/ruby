module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end 
  end
  private

  def require_authentication
    token = extract_bearer_token
    return render_unauthorized("Missing authentication token") if token.blank?
    
    payload = HashWithIndifferentAccess.new(JwtService.decode(token))
    user = User.find_by(id: payload[:user_id])
    return render_unauthorized("User not found") if user.nil?

    Current.user = user
  rescue JWT::ExpiredSignature
    render_unauthorized("Access token expired")
  rescue JWT::DecodeError
    render_unauthorized("Invalid access token")
  end

  def require_admin!
    return if Current.user&.admin?

    render_error(code: "FORBIDDEN", message: "Bạn không có quyền thực hiện thao tác này", status: :forbidden)
  end

  def extract_bearer_token 
    header = request.headers["Authorization"]
    return nil if header.blank?
    
    match = header.match(/\ABearer ([^ ]+)\z/)
    return nil if match.blank?

    match[1]
  end

  def render_unauthorized(message = "Unauthorized")
    render_error(code: "UNAUTHORIZED", message: message, status: :unauthorized)
  end
end
