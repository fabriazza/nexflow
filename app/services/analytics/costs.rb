module Analytics
  class Costs
    def initialize(meters:, from:, to:)
      @meters = meters.respond_to?(:to_a) ? meters.to_a : Array(meters)
      @from = UsageSeries.normalize_time(from).beginning_of_day
      @to = UsageSeries.normalize_time(to).end_of_day
    end

    def call
      series = UsageSeries.new(meters: @meters, from: @from, to: @to, bucket: :day).call

      series.group_by(&:utility_type).map do |utility_type, utility_series|
        build_utility_cost(utility_type, utility_series)
      end
    end

    private

    def build_utility_cost(utility_type, utility_series)
      usage_by_month_tariff = Hash.new { |h, k| h[k] = 0.to_d }
      tariffs_by_id = {}
      missing_tariff = false
      user = utility_series.first.meter.user

      utility_series.each do |s|
        s.buckets.each do |time, value|
          tariff = resolve_tariff(user, utility_type, time.to_date)
          if tariff.nil?
            missing_tariff = true
            next
          end
          tariffs_by_id[tariff.id] = tariff
          key = [ time.to_date.beginning_of_month, tariff.id ]
          usage_by_month_tariff[key] += value.to_d
        end
      end

      variable_cost = usage_by_month_tariff.sum(0.to_d) do |(month, tariff_id), usage|
        price_usage(usage, tariffs_by_id[tariff_id])
      end

      fixed_cost = fixed_charges(user, utility_type)
      currency = tariffs_by_id.values.first&.currency || user.currency

      {
        utility_type: utility_type,
        currency: currency,
        total: (variable_cost + fixed_cost).round(2),
        has_tariff: !missing_tariff && tariffs_by_id.any?
      }
    end

    def resolve_tariff(user, utility_type, date)
      @tariff_cache ||= {}
      @tariff_cache[[ user.id, utility_type.id, date ]] ||= Tariff.resolve(user: user, utility_type: utility_type, date: date)
    end

    def price_usage(usage, tariff)
      return 0.to_d if usage <= 0
      brackets = normalized_brackets(tariff)

      if brackets.empty?
        usage * tariff.price_per_unit.to_d
      else
        remaining = usage
        cost = 0.to_d
        brackets.each do |bracket|
          break if remaining <= 0

          up_to = bracket[:up_to]
          quantity = up_to ? [ remaining, up_to ].min : remaining
          cost += quantity * bracket[:price]
          remaining -= quantity
        end
        cost += remaining * tariff.price_per_unit.to_d if remaining.positive?
        cost
      end
    end

    def normalized_brackets(tariff)
      Array(tariff.tier_brackets).filter_map do |tier|
        next unless tier.is_a?(Hash)

        hash = tier.to_h.stringify_keys
        up_to = hash["up_to"].present? ? BigDecimal(hash["up_to"].to_s) : nil
        price = BigDecimal(hash["price"].to_s)
        { up_to: up_to, price: price }
      rescue ArgumentError, TypeError
        nil
      end.sort_by { |b| b[:up_to] || Float::INFINITY }
    end

    def fixed_charges(user, utility_type)
      total = 0.to_d
      month = @from.to_date.beginning_of_month
      last_month = @to.to_date.beginning_of_month

      while month <= last_month
        tariff = resolve_tariff(user, utility_type, month)
        if tariff && tariff.fixed_charge_monthly.positive?
          days_in_month = month.end_of_month.day
          overlap_start = [ month, @from.to_date ].max
          overlap_end = [ month.end_of_month, @to.to_date ].min
          overlap_days = [ (overlap_end - overlap_start).to_i + 1, 0 ].max
          total += tariff.fixed_charge_monthly.to_d * overlap_days / days_in_month
        end
        month = month.next_month
      end

      total
    end
  end
end
