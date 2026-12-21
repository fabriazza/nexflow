module Analytics
  class Statistics
    def initialize(meters:, from:, to:)
      @meters = meters.respond_to?(:to_a) ? meters.to_a : Array(meters)
      @from = UsageSeries.normalize_time(from).beginning_of_day
      @to = UsageSeries.normalize_time(to).end_of_day
    end

    def call
      days = [ (@to.to_date - @from.to_date).to_i + 1, 1 ].max
      previous_from = @from.to_date - days
      previous_to = @from.to_date - 1.day

      current = UsageSeries.new(meters: @meters, from: @from, to: @to, bucket: :day).call
      previous = UsageSeries.new(meters: @meters, from: previous_from, to: previous_to, bucket: :day).call

      current.select { |s| s.buckets.any? }.group_by(&:utility_type).map do |utility_type, series|
        meter_ids = series.map { |s| s.meter.id }
        total = sum_buckets(series)
        previous_total = sum_buckets(previous.select { |s| s.utility_type.id == utility_type.id })
        peak = series.flat_map { |s| s.buckets.values }.max || 0.to_d

        {
          utility_type: utility_type,
          unit: series.first.unit,
          total: total,
          average_daily: total / days,
          peak: peak,
          previous_total: previous_total,
          change_percent: previous_total.positive? ? ((total - previous_total) / previous_total * 100).round(1) : nil,
          readings_count: Consumption.where(meter_id: meter_ids, recorded_at: @from..@to).count,
          last_recorded_at: @meters.select { |m| m.utility_type_id == utility_type.id }.map(&:last_recorded_at).compact.max
        }
      end
    end

    private

    def sum_buckets(series)
      series.sum(0.to_d) { |s| s.buckets.values.sum(0.to_d) }
    end
  end
end
