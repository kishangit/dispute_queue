class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :authenticate_user!
  before_action :set_time_zone

  private

  def require_admin!
    unless current_user&.admin?
      redirect_to root_path, alert: "You are not authorized to access this page."
    end
  end

  def require_reviewer_or_admin!
    unless current_user&.admin? || current_user&.reviewer?
      redirect_to root_path, alert: "You are not authorized to perform this action."
    end
  end

  def set_time_zone
    Time.zone = current_user&.time_zone_or_default || "UTC"
  end
end
