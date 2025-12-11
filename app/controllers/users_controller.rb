class UsersController < ApplicationController
  before_action :set_user, only: [:update]
  before_action :require_admin!, only: [:update]

  def index
    @users = User.order(created_at: :desc)
  end

  def update
    if @user.update(user_params)
      redirect_to users_path, notice: "User role updated successfully"
    else
      redirect_to users_path, alert: "Failed to update user: #{@user.errors.full_messages.join(', ')}"
    end
  end

  private

  def set_user
    @user = User.find(params[:id])
  end

  def user_params
    params.require(:user).permit(:role)
  end
end
