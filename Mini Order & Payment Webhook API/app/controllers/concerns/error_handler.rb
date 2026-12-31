module ErrorHandler
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
    rescue_from ActiveRecord::RecordInvalid, with: :render_unprocessable
    rescue_from ActionController::ParameterMissing, with: :render_bad_request
    rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized
  end

  private

  def user_not_authorized
    render_error(code: "FORBIDDEN", message: "Bạn không có quyền thực hiện thao tác này", status: :forbidden)
  end

  def render_not_found(exception)
    render_error(code: "NOT_FOUND", message: "#{exception.model || 'Record'} không tồn tại", status: :not_found)
  end

  def render_unprocessable(exception)
    render_error(
      code: "VALIDATION_ERROR",
      message: "Dữ liệu không hợp lệ",
      details: exception.record.errors.full_messages,
      status: :unprocessable_content
    )
  end

  def render_bad_request(exception)
    render_error(code: "BAD_REQUEST", message: exception.message, status: :bad_request)
  end

  def render_error(code:, message:, status:, details: nil)
    payload = { error: { code: code, message: message } }
    payload[:error][:details] = details if details.present?
    render json: payload, status: status
  end
end
