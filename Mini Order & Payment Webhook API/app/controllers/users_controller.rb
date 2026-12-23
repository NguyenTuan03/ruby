class UsersController < ApplicationController
  allow_unauthenticated_access only: %i[create]
  before_action :require_admin!, only: %i[index show]
  before_action :set_user, only: %i[show]

  # GET /api/v1/users (Admin only)
  def index
    users = User.order(:id)
    render json: users.map { |u| serialize_user(u) }, status: :ok
  end

  # GET /api/v1/users/:id (Admin only)
  def show
    render json: serialize_user(@user), status: :ok
  end

  # GET /api/v1/auth/me
  def me
    render json: { user: serialize_user(Current.user) }, status: :ok
  end

  # POST /api/v1/auth/register
  def create
    user = User.new(register_params)
    return render json: { errors: user.errors.full_messages }, status: :unprocessable_content unless user.save

    render json: { user: serialize_user(user) }, status: :created
  end

  private

  def set_user
    @user = User.find(params.expect(:id))
  rescue ActiveRecord::RecordNotFound
    render json: { error: "User not found" }, status: :not_found
  end

  def register_params
    params.permit(:email_address, :password, :password_confirmation, :name)
  end

  def serialize_user(user)
    {
      id: user.id,
      email_address: user.email_address,
      name: user.name,
      role: user.role,
      created_at: user.created_at
    }
  end
end
