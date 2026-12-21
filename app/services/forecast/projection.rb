module Forecast
  # Explainable statistical projection:
  # - daily: Holt exponential smoothing with linear trend
  # - monthly: linear regression, with multiplicative seasonal indices when >= 24 complete months exist
  class Projection
    DAILY_ALPHA = 0.3
    DAILY_BETA = 0.1
    SEASONAL_MIN_MONTHS = 24
    Z_SCORE = 1.28

    Result = Struct.new(:method, :history_points, :confidence, :points, keyword_init: true) do
      def to_h
        {
          method: method,
          history_points: history_points,
          confidence: confidence,
          points: points
        }
      end
    end

    # buckets: Hash<Time or Date, BigDecimal/Float>, one per period
    def initialize(buckets:, bucket:, as_of: Date.current)
      @buckets = buckets.transform_keys { |k| k.to_date }
      @bucket = bucket.to_sym
      @as_of = as_of.to_date
    end

    def daily(horizon: 7)
      history = daily_history
      return empty_result("holt_linear") if history.empty?

      values = history.map { |h| h[:value].to_f }
      level = values.first
      trend = 0.0
      residuals = []

      values.each_with_index do |value, index|
        fitted = level + trend
        residuals << (value - fitted) if index.positive?
        new_level = DAILY_ALPHA * value + (1 - DAILY_ALPHA) * fitted
        trend = DAILY_BETA * (new_level - level) + (1 - DAILY_BETA) * trend
        level = new_level
      end

      sigma = standard_deviation(residuals)
      start_date = @as_of + 1

      points = (1..horizon).map do |step|
        date = start_date + step - 1
        value = [ level + step * trend, 0.0 ].max
        band = Z_SCORE * sigma * Math.sqrt(step)
        { date: date, value: value.round(4), lower: [ value - band, 0.0 ].max.round(4), upper: (value + band).round(4) }
      end

      Result.new(
        method: "holt_linear",
        history_points: history.size,
        confidence: confidence_for_daily(history.size),
        points: points
      )
    end

    def monthly(horizon: 3)
      history = monthly_history
      return empty_result("linear_regression") if history.empty?

      if history.size == 1
        single = history.first
        points = (1..horizon).map do |step|
          date = (single[:date].beginning_of_month + step.months)
          { date: date, value: single[:value].to_f.round(4), lower: single[:value].to_f.round(4), upper: single[:value].to_f.round(4) }
        end
        return Result.new(method: "linear_regression", history_points: 1, confidence: "low", points: points)
      end

      xs = history.each_with_index.map { |_, i| i.to_f }
      ys = history.map { |h| h[:value].to_f }
      slope, intercept = linear_regression(xs, ys)
      residuals = xs.zip(ys).map { |x, y| y - (intercept + slope * x) }
      sigma = standard_deviation(residuals)

      seasonal = seasonal_indices(history)
      last_month = history.last[:date].beginning_of_month
      start_month = last_month + 1.month

      points = (0...horizon).map do |i|
        date = start_month + i.months
        base = [ intercept + slope * (xs.size + i), 0.0 ].max
        factor = seasonal ? seasonal[date.month] : 1.0
        value = base * factor
        band = Z_SCORE * sigma * Math.sqrt(i + 1) * (seasonal ? factor : 1.0)
        { date: date, value: value.round(4), lower: [ value - band, 0.0 ].max.round(4), upper: (value + band).round(4) }
      end

      Result.new(
        method: seasonal ? "linear_regression_seasonal" : "linear_regression",
        history_points: history.size,
        confidence: confidence_for_monthly(history.size),
        points: points
      )
    end

    private

    def daily_history
      end_date = @as_of - 1
      return [] if @buckets.empty?

      first_date = @buckets.keys.min
      end_date = [ end_date, @buckets.keys.max ].min if @buckets.keys.max < end_date
      return [] if first_date > end_date

      (first_date..end_date).map do |date|
        { date: date, value: (@buckets[date] || 0).to_f }
      end
    end

    def monthly_history
      grouped = Hash.new(0.to_d)
      @buckets.each do |date, value|
        month = date.beginning_of_month
        next if month == @as_of.beginning_of_month

        grouped[month] += value.to_d
      end

      grouped.sort_by { |month, _| month }.map { |month, value| { date: month, value: value } }
    end

    def seasonal_indices(history)
      return nil if history.size < SEASONAL_MIN_MONTHS

      overall = history.sum { |h| h[:value].to_f } / history.size
      return nil if overall <= 0

      by_month = history.group_by { |h| h[:date].month }
      indices = (1..12).to_h do |month|
        entries = by_month[month]
        ratio = if entries.blank?
          1.0
        else
          avg = entries.sum { |h| h[:value].to_f } / entries.size
          avg / overall
        end
        [ month, ratio ]
      end

      mean = indices.values.sum / 12.0
      mean.positive? ? indices.transform_values { |i| i / mean } : nil
    end

    def linear_regression(xs, ys)
      n = xs.size
      sum_x = xs.sum
      sum_y = ys.sum
      sum_xy = xs.zip(ys).sum { |x, y| x * y }
      sum_xx = xs.sum { |x| x * x }
      denominator = n * sum_xx - sum_x * sum_x
      return [ 0.0, sum_y / n ] if denominator.zero?

      slope = (n * sum_xy - sum_x * sum_y) / denominator
      intercept = (sum_y - slope * sum_x) / n
      [ slope, intercept ]
    end

    def standard_deviation(values)
      return 0.0 if values.empty?

      mean = values.sum / values.size
      variance = values.sum { |v| (v - mean)**2 } / values.size
      Math.sqrt(variance)
    end

    def confidence_for_daily(points)
      if points >= 14
        "high"
      elsif points >= 3
        "medium"
      else
        "low"
      end
    end

    def confidence_for_monthly(points)
      if points >= SEASONAL_MIN_MONTHS
        "high"
      elsif points >= 6
        "medium"
      else
        "low"
      end
    end

    def empty_result(method)
      Result.new(method: method, history_points: 0, confidence: "low", points: [])
    end
  end
end
