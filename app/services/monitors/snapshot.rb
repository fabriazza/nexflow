module Monitors
  class Snapshot
    UTILITY_COLORS = {
      "electricity" => "#f0b44c",
      "gas" => "#4da3ff",
      "water" => "#5fd68a"
    }.freeze
    FALLBACK_COLORS = %w[#c084fc #ff6b6b #38bdf8].freeze

    def initialize(user, locale: I18n.locale)
      @user = user
      @locale = locale.to_s
      @today = Date.current
      @month_start = @today.beginning_of_month
    end

    def call
      utilities = build_utilities
      last_reading = @user.consumptions.maximum(:recorded_at)
      last_sync = @user.ingestion_sources.maximum(:last_seen_at)
      last_update = [ last_reading, @user.consumptions.maximum(:updated_at), last_sync ].compact.max

      {
        generated_at: Time.current.iso8601,
        locale: @locale,
        currency: @user.currency,
        last_reading_at: last_reading&.iso8601,
        last_sync_at: last_update&.iso8601,
        utilities: utilities
      }
    end

    private

    def build_utilities
      meters = @user.meters.includes(:utility_type).active.to_a
      grouped = meters.group_by(&:utility_type)

      grouped.each_with_index.map do |(utility_type, utility_meters), index|
        build_utility(utility_type, utility_meters, index)
      end
    end

    def build_utility(utility_type, meters, index)
      month_stats = Analytics::Statistics.new(meters: meters, from: @month_start, to: @today).call.first
      month_cost = Analytics::Costs.new(meters: meters, from: @month_start, to: @today).call.first

      daily_buckets = aggregate(meters, from: @today - 89.days, to: @today, bucket: :day)
      monthly_buckets = aggregate(meters, from: @today - 730.days, to: @today, bucket: :month)

      daily_forecast = Forecast::Projection.new(buckets: daily_buckets, bucket: :day, as_of: @today).daily(horizon: 30)
      monthly_forecast = Forecast::Projection.new(buckets: monthly_buckets, bucket: :month, as_of: @today).monthly(horizon: 6)

      thirty_day_map = aggregate(meters, from: @today - 29.days, to: @today, bucket: :day)
      twelve_month_map = aggregate(meters, from: @today.beginning_of_month - 11.months, to: @today, bucket: :month)

      {
        slug: utility_type.slug.to_s.presence || "utility-#{utility_type.id}",
        name: utility_type.display_name,
        unit: meters.first.unit,
        color: UTILITY_COLORS[utility_type.slug.to_s] || FALLBACK_COLORS[index % FALLBACK_COLORS.size],
        total: (month_stats&.dig(:total) || 0).to_f.round(4),
        avg_daily: (month_stats&.dig(:average_daily) || 0).to_f.round(4),
        peak: (month_stats&.dig(:peak) || 0).to_f.round(4),
        change_percent: month_stats&.dig(:change_percent),
        has_tariff: month_cost ? month_cost[:has_tariff] : false,
        cost: month_cost ? month_cost[:total].to_f.round(2) : 0.0,
        cost_currency: month_cost ? month_cost[:currency] : @user.currency,
        forecast_daily: daily_forecast.points.map { |p| { date: p[:date].iso8601, value: p[:value], lower: p[:lower], upper: p[:upper] } },
        forecast_monthly: monthly_forecast.points.map { |p| { date: p[:date].iso8601, value: p[:value], lower: p[:lower], upper: p[:upper] } },
        forecast_daily_7: daily_forecast.points.first(7).sum { |p| p[:value] }.round(4),
        forecast_daily_30: daily_forecast.points.first(30).sum { |p| p[:value] }.round(4),
        confidence: daily_forecast.confidence,
        charts: {
          daily: chart_payload(thirty_day_map, from: @today - 29.days, to: @today, bucket: :day),
          monthly: chart_payload(twelve_month_map, from: @today.beginning_of_month - 11.months, to: @today, bucket: :month)
        }
      }
    end

    def aggregate(meters, from:, to:, bucket:)
      series = Analytics::UsageSeries.new(meters: meters, from: from, to: to, bucket: bucket).call
      combined = Hash.new(0.to_d)
      series.each { |s| s.buckets.each { |key, value| combined[key] += value.to_d } }
      combined
    end

    def chart_payload(buckets, from:, to:, bucket:)
      keys = Analytics::UsageSeries.bucket_keys(from: from, to: to, bucket: bucket)
      {
        x: keys.map { |key| key.to_i },
        data: keys.map { |key| buckets[key] ? buckets[key].to_f.round(4) : nil }
      }
    end
  end
end
