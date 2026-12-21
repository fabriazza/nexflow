class DashboardController < ApplicationController
  before_action :authenticate_user!

  RANGE_DAYS = { "7d" => 7, "30d" => 30, "90d" => 90, "12m" => 365 }.freeze
  COLORS = %w[#4da3ff #f0b44c #5fd68a #c084fc #ff6b6b #38bdf8].freeze

  def index
    @meters = current_user.meters.includes(:utility_type).order(:name)
    resolve_range
    @selected_meters = scoped_meters

    @statistics = Analytics::Statistics.new(meters: @selected_meters, from: @start_date, to: @end_date).call
    @costs = Analytics::Costs.new(meters: @selected_meters, from: @start_date, to: @end_date).call.index_by { |cost| cost[:utility_type].id }
    @bucket = Analytics::UsageSeries.select_bucket_for(@range_days)
    @forecasts = build_forecasts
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

  def build_forecasts
    @selected_meters.group_by(&:utility_type).map do |utility_type, meters|
      daily_buckets = aggregate_buckets(meters, from: @end_date - 90.days, to: @end_date, bucket: :day)
      monthly_buckets = aggregate_buckets(meters, from: @end_date - 730.days, to: @end_date, bucket: :month)

      daily = Forecast::Projection.new(buckets: daily_buckets, bucket: :day, as_of: @end_date).daily(horizon: 30)
      monthly = Forecast::Projection.new(buckets: monthly_buckets, bucket: :month, as_of: @end_date).monthly(horizon: 12)

      {
        utility_type: utility_type,
        unit: meters.first.unit,
        daily: daily,
        monthly: monthly,
        daily_7_total: daily.points.first(7).sum { |p| p[:value] },
        daily_30_total: daily.points.first(30).sum { |p| p[:value] }
      }
    end
  end

  def aggregate_buckets(meters, from:, to:, bucket:)
    series = Analytics::UsageSeries.new(meters: meters, from: from, to: to, bucket: bucket).call
    combined = Hash.new(0.to_d)
    series.each do |s|
      s.buckets.each { |key, value| combined[key] += value.to_d }
    end
    combined
  end

  def build_charts
    series = Analytics::UsageSeries.new(meters: @selected_meters, from: @start_date, to: @end_date, bucket: @bucket).call
    keys = Analytics::UsageSeries.bucket_keys(from: @start_date, to: @end_date, bucket: @bucket)
    forecast_by_utility = @forecasts.index_by { |f| f[:utility_type].id }

    series.group_by(&:utility_type).map do |utility_type, utility_series|
      datasets = utility_series.each_with_index.map do |s, index|
        {
          label: s.meter.name,
          color: COLORS[index % COLORS.size],
          fill: color_with_alpha(COLORS[index % COLORS.size], 0.08),
          data: keys.map { |key| s.buckets[key] ? s.buckets[key].to_f.round(4) : nil }
        }
      end

      x_keys = keys.dup
      forecast = forecast_by_utility[utility_type.id]
      if @bucket == :day && forecast && forecast[:daily].points.any?
        points = forecast[:daily].points.first(14)
        future_keys = points.map { |p| p[:date].in_time_zone }
        x_keys.concat(future_keys)
        datasets.each { |dataset| dataset[:data] = dataset[:data] + Array.new(future_keys.size) }
        datasets << {
          label: t("dashboard.chart_forecast"),
          color: "#f0b44c",
          dash: [ 5, 4 ],
          data: Array.new(keys.size) + points.map { |p| p[:value] }
        }
      end

      {
        utility: utility_type.display_name,
        unit: utility_series.first.unit,
        accent: utility_type.slug,
        payload: {
          x: x_keys.map { |key| key.to_i },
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
