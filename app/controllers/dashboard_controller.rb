class DashboardController < ApplicationController
  before_action :authenticate_user!

  def index
    @meters = current_user.meters.includes(:utility_type).order(:name)
    @start_date = parse_date(params[:start_date]) || 30.days.ago.to_date
    @end_date = parse_date(params[:end_date]) || Date.current
    @meter_id = params[:meter_id].presence

    scope = current_user.consumptions.includes(meter: [ :utility_type ])
                      .where(recorded_at: @start_date.beginning_of_day..@end_date.end_of_day)
    scope = scope.where(meter_id: current_user.meters.where(id: @meter_id).select(:id)) if @meter_id

    @statistics = Consumption.calculate_statistics_with_date_range(scope, @start_date.to_s, @end_date.to_s)
    @consumptions = scope.recent_first
    @recent_consumptions = scope.order(recorded_at: :desc).limit(8)
  end

  private

  def parse_date(value)
    Date.parse(value.to_s) if value.present?
  rescue ArgumentError
    nil
  end
end
