class ReportsController < ApplicationController
  before_action :require_admin!

  def daily_dispute_volume
    parse_date_range
    disputes = fetch_disputes_by_date_range
    @daily_data = group_disputes_by_day(disputes)
    calculate_daily_totals

    respond_to do |format|
      format.html
      format.json
    end
  rescue ArgumentError => e
    handle_date_error(e)
  end

  def time_to_decision
    closed_disputes = fetch_closed_disputes
    disputes_with_duration = calculate_dispute_durations(closed_disputes)
    @weekly_data = group_by_week_and_calculate_percentiles(disputes_with_duration)
    calculate_overall_statistics(disputes_with_duration)
    @user_time_zone = current_user.time_zone_or_default

    respond_to do |format|
      format.html
      format.json
    end
  end

  private

  def parse_date_range
    user_tz = current_user.time_zone_or_default
    end_date = params[:to].present? ? Date.parse(params[:to]) : Date.current
    start_date = params[:from].present? ? Date.parse(params[:from]) : (end_date - 30.days)

    # Ensure start_date is before end_date
    start_date, end_date = end_date, start_date if start_date > end_date

    @start_date = start_date
    @end_date = end_date
    @user_time_zone = user_tz
  end

  def fetch_disputes_by_date_range
    start_datetime = @start_date.beginning_of_day.in_time_zone(@user_time_zone)
    end_datetime = @end_date.end_of_day.in_time_zone(@user_time_zone)
    Dispute.where(opened_at: start_datetime.utc..end_datetime.utc)
  end

  def group_disputes_by_day(disputes)
    disputes.group_by do |dispute|
      dispute.opened_at.in_time_zone(@user_time_zone).to_date
    end.map do |date, day_disputes|
      {
        date: date,
        count: day_disputes.count,
        total_amount_cents: day_disputes.sum(&:amount_cents),
        total_amount: day_disputes.sum(&:amount_cents) / 100.0
      }
    end.sort_by { |d| d[:date] }
  end

  def calculate_daily_totals
    @total_count = @daily_data.sum { |d| d[:count] }
    @total_amount_cents = @daily_data.sum { |d| d[:total_amount_cents] }
    @total_amount = @total_amount_cents / 100.0
  end

  def handle_date_error(error)
    @error = "Invalid date format: #{error.message}"
    @daily_data = []
    @total_count = 0
    @total_amount = 0
    @start_date = @start_date rescue Date.current - 30.days
    @end_date = @end_date rescue Date.current
    @user_time_zone = @user_time_zone rescue current_user.time_zone_or_default

    respond_to do |format|
      format.html { render :daily_dispute_volume }
      format.json { render json: { error: @error }, status: :bad_request }
    end
  end

  def fetch_closed_disputes
    Dispute.where(status: %w[won lost])
           .where.not(opened_at: nil)
           .where.not(closed_at: nil)
  end

  def calculate_dispute_durations(disputes)
    user_tz = current_user.time_zone_or_default

    disputes.map do |dispute|
      duration_seconds = dispute.duration_in_seconds
      next nil unless duration_seconds

      closed_week = dispute.closed_at.in_time_zone(user_tz).beginning_of_week

      {
        dispute: dispute,
        duration_seconds: duration_seconds,
        duration_days: dispute.duration_in_days,
        week_start: closed_week.to_date
      }
    end.compact
  end

  def group_by_week_and_calculate_percentiles(disputes_with_duration)
    disputes_with_duration.group_by { |d| d[:week_start] }.map do |week_start, week_disputes|
      durations = week_disputes.map { |d| d[:duration_days] }.sort
      count = durations.length

      p50 = calculate_percentile(durations, 50)
      p90 = calculate_percentile(durations, 90)

      {
        week_start: week_start,
        week_end: week_start + 6.days,
        count: count,
        p50_days: p50,
        p90_days: p90,
        p50_hours: (p50 * 24).round(1),
        p90_hours: (p90 * 24).round(1)
      }
    end.sort_by { |d| d[:week_start] }.reverse
  end

  def calculate_overall_statistics(disputes_with_duration)
    all_durations = disputes_with_duration.map { |d| d[:duration_days] }.sort
    @overall_count = all_durations.length
    @overall_p50 = calculate_percentile(all_durations, 50)
    @overall_p90 = calculate_percentile(all_durations, 90)
  end

  def calculate_percentile(sorted_array, percentile)
    return 0 if sorted_array.empty?

    index = (percentile / 100.0) * (sorted_array.length - 1)
    lower = sorted_array[index.floor]
    upper = sorted_array[index.ceil]

    # Linear interpolation to calculate percentile
    weight = index - index.floor
    (lower * (1 - weight) + upper * weight).round(2)
  end
end
