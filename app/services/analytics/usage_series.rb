module Analytics
  # Converts raw readings into usage per bucket.
  # Interval meters store direct usage; cumulative meters are diffed
  # (negative deltas are treated as meter resets/anomalies and skipped).
  class UsageSeries
    BUCKETS = %i[hour day week month year].freeze

    Series = Struct.new(:meter, :utility_type, :unit, :buckets, keyword_init: true)

    def initialize(meters:, from:, to:, bucket: :day)
      @meters = meters.respond_to?(:to_a) ? meters.to_a : Array(meters)
      @from = normalize_time(from).beginning_of_day
      @to = normalize_time(to).end_of_day
      @bucket = bucket.to_sym
      raise ArgumentError, "unsupported bucket #{@bucket}" unless BUCKETS.include?(@bucket)
    end

    def call
      @meters.map { |meter| build_series(meter) }
    end

    def self.bucket_start(time, bucket)
      t = time.in_time_zone
      case bucket.to_sym
      when :hour then t.beginning_of_hour
      when :day then t.beginning_of_day
      when :week then t.beginning_of_week
      when :month then t.beginning_of_month
      when :year then t.beginning_of_year
      end
    end

    def self.next_bucket(time, bucket)
      case bucket.to_sym
      when :hour then time + 1.hour
      when :day then time + 1.day
      when :week then time + 1.week
      when :month then time.next_month
      when :year then time.next_year
      end
    end

    def self.bucket_keys(from:, to:, bucket:)
      keys = []
      current = bucket_start(normalize_time(from), bucket)
      finish = bucket_start(normalize_time(to), bucket)
      while current <= finish
        keys << current
        current = next_bucket(current, bucket)
        break if keys.size > 100_000
      end
      keys
    end

    def self.normalize_time(value)
      case value
      when String then Time.zone.parse(value)
      when DateTime then value.in_time_zone
      when Date then Time.zone.local(value.year, value.month, value.day)
      else value.in_time_zone
      end
    end

    def self.select_bucket_for(days)
      days <= 2 ? :hour : days <= 92 ? :day : :month
    end

    private

    def build_series(meter)
      buckets = if meter.cumulative?
        cumulative_buckets(meter)
      else
        interval_buckets(meter)
      end

      Series.new(meter: meter, utility_type: meter.utility_type, unit: meter.unit, buckets: buckets)
    end

    def interval_buckets(meter)
      sql = "date_trunc('#{@bucket}', recorded_at)"
      rows = Consumption.where(meter_id: meter.id, recorded_at: @from..@to)
                        .group(Arel.sql(sql))
                        .sum(:value)

      rows.each_with_object({}) do |(timestamp, sum), buckets|
        time = timestamp.is_a?(String) ? Time.zone.parse(timestamp) : timestamp
        buckets[self.class.bucket_start(time, @bucket)] = sum.to_d
      end
    end

    def cumulative_buckets(meter)
      buckets = {}
      previous = Consumption.where(meter_id: meter.id)
                            .where("recorded_at < ?", @from)
                            .order(recorded_at: :desc)
                            .pick(:recorded_at, :value)

      previous_value = previous&.last

      Consumption.where(meter_id: meter.id, recorded_at: @from..@to)
                 .order(:recorded_at)
                 .pluck(:recorded_at, :value)
                 .each do |recorded_at, value|
        if !previous_value.nil?
          delta = value.to_d - previous_value.to_d
          if delta >= 0
            key = self.class.bucket_start(recorded_at, @bucket)
            buckets[key] = (buckets[key] || 0.to_d) + delta
          else
            Rails.logger.warn("[UsageSeries] negative cumulative delta for meter=#{meter.slug} at=#{recorded_at} delta=#{delta}")
          end
        end
        previous_value = value
      end

      buckets
    end

    def normalize_time(value)
      self.class.normalize_time(value)
    end
  end
end
