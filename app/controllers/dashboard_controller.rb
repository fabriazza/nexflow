class DashboardController < ApplicationController
  before_action :authenticate_user!

  RANGE_DAYS = { "7d" => 7, "30d" => 30, "90d" => 90, "12m" => 365 }.freeze
  COLORS = %w[#4da3ff #f0b44c #5fd68a #c084fc #ff6b6b #38bdf8].freeze

  def index
    @meters = current_user.meters.includes(:utility_type).order(:name)
    resolve_range
    @selected_meters = scoped_meters

    @statistics = Analytics::Statistics.new(meters: @selected_meters, from: @start_date, to: @end_date).call
    @bucket = Analytics::UsageSeries.select_bucket_for(@range_days)
    @charts = build_charts
    @recent_consumptions = current_user.consumptions.includes(meter: [ :utility_type ])
                                        .where(recorded_at: @start_date.beginning_of_day..@end_date.end_of_day)
                                        .order(recorded_at: :desc).limit(8)
  end

  private

  def resolve_range
    if params[:start_date].present? || params[:end_date].present?
      @start_date = parse_date(params[:start_date]) || 30.days.ago.to_date
      @end_date = parse_date(params[:end_date]) || Date.current
      @range = "custom"
    else
      @range = RANGE_DAYS.key?(params[:range].to_s) ? params[:range].to_s : "30d"
      @end_date = Date.current
      @start_date = (@end_date - RANGE_DAYS.fetch(@range) + 1)
    end
    @range_days = [ (@end_date - @start_date).to_i, 0 ].max
  end

  def scoped_meters
    if params[:meter_id].present?
      @meters.select { |m| m.id.to_s == params[:meter_id].to_s }
    else
      @meters
    end
  end

  def build_charts
    series = Analytics::UsageSeries.new(meters: @selected_meters, from: @start_date, to: @end_date, bucket: @bucket).call
    keys = Analytics::UsageSeries.bucket_keys(from: @start_date, to: @end_date, bucket: @bucket)

    series.group_by(&:utility_type).map do |utility_type, utility_series|
      datasets = utility_series.each_with_index.map do |s, index|
        {
          label: s.meter.name,
          color: COLORS[index % COLORS.size],
          fill: color_with_alpha(COLORS[index % COLORS.size], 0.08),
          data: keys.map { |key| s.buckets[key] ? s.buckets[key].to_f.round(4) : nil }
        }
      end

      {
        utility: utility_type.display_name,
        unit: utility_series.first.unit,
        accent: utility_type.slug,
        payload: {
          x: keys.map { |key| key.to_i },
          series: datasets
        }
      }
    end
  end

  def color_with_alpha(hex, alpha)
    r, g, b = hex.delete("#").scan(/../).map { |c| c.to_i(16) }
    "rgba(#{r},#{g},#{b},#{alpha})"
  end

  def parse_date(value)
    Date.parse(value.to_s) if value.present?
  rescue ArgumentError
    nil
  end
end
