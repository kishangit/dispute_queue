class ReportsController < ApplicationController
  before_action :require_admin!

  def daily_dispute_volume
    # reporting logic
  end

  def time_to_decision
    # reporting logic
  end
end
