class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[create refresh]
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> {
               response.set_header("Retry-After", 3.minutes.to_i.to_s)
               render_error(code: "RATE_LIMITED", message: "Too many login attempts. Try again later.", status: :too_many_requests)
             }

  # POST /api/v1/auth/login
  def create
    user = User.authenticate_by(email_address: login_params[:email_address], password: login_params[:password])
    return render_unauthorized("Invalid email or password") if user.nil?

    access_token, raw_refresh = issue_tokens_for(user)
    set_refresh_cookie(raw_refresh)

    render json: { access_token: access_token, user: { id: user.id, email: user.email_address, role: user.role } }, status: :ok
  end

  # POST /api/v1/auth/refresh
  def refresh
    raw_token = cookies.signed[:refresh_token]
    return render_unauthorized("Missing refresh token") if raw_token.blank?

    session = Session.find_by(token_digest: Session.digest(raw_token))
    return render_unauthorized("Invalid refresh token") if session.nil?

    # Phát hiện token đã bị thu hồi mà vẫn đem dùng lại -> thu hồi toàn bộ phiên của user
    if session.revoked?
      session.user.sessions.active.update_all(revoked_at: Time.current)
      clear_refresh_cookie
      return render_unauthorized("Refresh token reuse detected")
    end

    if session.expired?
      clear_refresh_cookie
      return render_unauthorized("Refresh token expired")
    end

    access_token, new_raw_refresh = rotate_tokens_for(session)
    set_refresh_cookie(new_raw_refresh)

    render json: { access_token: access_token }, status: :ok
  end

  # DELETE /api/v1/auth/logout
  def destroy
    raw_token = cookies.signed[:refresh_token]
    if raw_token.present?
      Session.find_by(token_digest: Session.digest(raw_token))&.revoke!
    end

    clear_refresh_cookie
    head :no_content
  end

  private

  def login_params
    params.permit(:email_address, :password)
  end

  def issue_tokens_for(user)
    raw_refresh = SecureRandom.hex(32)
    user.sessions.create!(
      token_digest: Session.digest(raw_refresh),
      expires_at: 7.days.from_now,
      user_agent: request.user_agent,
      ip_address: request.remote_ip
    )
    access_token = JwtService.encode({ user_id: user.id, role: user.role })
    [access_token, raw_refresh]
  end

  def rotate_tokens_for(old_session)
    ActiveRecord::Base.transaction do
      old_session.revoke!
      issue_tokens_for(old_session.user)
    end
  end

  def set_refresh_cookie(raw_token)
    cookies.signed[:refresh_token] = {
      value: raw_token,
      httponly: true,
      same_site: :lax,
      expires: 7.days.from_now
    }
  end

  def clear_refresh_cookie
    cookies.delete(:refresh_token, same_site: :lax)
  end
end