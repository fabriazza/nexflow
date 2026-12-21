class Consumption < ApplicationRecord
  SOURCES = %w[manual api webhook csv json knx mqtt].freeze

  belongs_to :user
  belongs_to :meter

  enum :source, SOURCES.index_with(&:itself), default: "manual", validate: true

  delegate :utility_type, :unit, to: :meter, allow_nil: true

  validates :value, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :recorded_at, presence: true
  validates :recorded_at, uniqueness: { scope: :meter_id }

  scope :by_utility_type, ->(utility_type_id) { where(meter_id: Meter.where(utility_type_id: utility_type_id).select(:id)) if utility_type_id.present? }
  scope :by_meter, ->(slug_or_id) { where(meter_id: Meter.where(slug: slug_or_id).or(Meter.where(id: slug_or_id.to_i)).select(:id)) if slug_or_id.present? }
  scope :recent_first, -> { order(recorded_at: :desc, created_at: :desc) }
  scope :from_date, ->(start_date) { where("consumptions.recorded_at >= ?", start_date) if start_date.present? }
  scope :to_date, ->(end_date) { where("consumptions.recorded_at <= ?", end_date.to_time.end_of_day) if end_date.present? }

  def self.monthly_summary_data(scope)
    scope.includes(:meter)
      .group_by { |c| [ c.meter.utility_type, c.recorded_at.beginning_of_month ] }
      .transform_values { |records| { sum: records.sum(&:value), count: records.count } }
  end

  def self.format_monthly_summary(monthly_data)
    result = {}

    monthly_data.each do |(utility_type, month), stats|
      result[utility_type.name] ||= {
        utility_type_id: utility_type.id,
        unit: utility_type.unit,
        periods: []
      }

      result[utility_type.name][:periods] << {
        date: month.strftime("%Y-%m"),
        value: stats[:sum].round(2),
        count: stats[:count]
      }
    end

    result.each_value { |data| data[:periods].sort_by! { |p| p[:date] } }
    result
  end

  def self.calculate_statistics(consumptions)
    stats = {}
    grouped = consumptions.group_by { |c| c.meter.utility_type }

    grouped.each do |utility_type, records|
      next if records.empty?

      values = records.map(&:value)
      dates = records.map(&:recorded_at).compact
      days = if dates.any?
        date_range = (dates.max.to_date - dates.min.to_date).to_i + 1
        date_range > 0 ? date_range : 1
      else
        1
      end

      stats[utility_type.id] = {
        utility_type: utility_type,
        total: values.sum,
        average_daily: values.sum / days.to_f,
        max_peak: values.max
      }
    end

    stats
  end

  def self.calculate_statistics_with_date_range(consumptions, start_date, end_date)
    stats = {}
    grouped = consumptions.group_by { |c| c.meter.utility_type }

    grouped.each do |utility_type, records|
      next if records.empty?

      values = records.map(&:value)
      days = if start_date.present? && end_date.present?
        date_range = (Date.parse(end_date.to_s) - Date.parse(start_date.to_s)).to_i + 1
        date_range > 0 ? date_range : 1
      else
        dates = records.map(&:recorded_at).compact
        if dates.any?
          date_range = (dates.max.to_date - dates.min.to_date).to_i + 1
          date_range > 0 ? date_range : 1
        else
          1
        end
      end

      stats[utility_type.id] = {
        utility_type: utility_type,
        total: values.sum,
        average_daily: values.sum / days.to_f,
        max_peak: values.max
      }
    end

    stats
  end
end
