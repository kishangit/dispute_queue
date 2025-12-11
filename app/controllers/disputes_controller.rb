class DisputesController < ApplicationController
  # Everyone signed in (including read_only) can see list & show
  before_action :set_dispute, only: [:show, :update, :transition]

  # Only reviewers + admins can change state
  before_action :require_reviewer_or_admin!, only: [:update, :transition]

  def index
    @disputes = Dispute.order(created_at: :desc)
  end

  def show
  end

  def transition
    # logic to move dispute to another state
  end

  private

  def set_dispute
    @dispute = Dispute.find(params[:id])
  end
end
