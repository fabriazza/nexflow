require "rails_helper"

RSpec.describe Forecast::Projection do
  let(:as_of) { Date.new(2025, 6, 30) }

  describe "daily" do
    it "projects a flat daily series with a confidence band" do
      buckets = (Date.new(2025, 6, 1)..as_of).index_with { |_d| 10.0 }
      result = described_class.new(buckets: buckets, bucket: :day, as_of: as_of).daily(horizon: 7)

      expect(result.method).to eq("holt_linear")
      expect(result.history_points).to eq(29)
      expect(result.confidence).to eq("high")
      expect(result.points.size).to eq(7)
      expect(result.points.first[:date]).to eq(as_of + 1)
      expect(result.points.last[:date]).to eq(as_of + 7)
      expect(result.points.first[:value]).to be_within(0.2).of(10.0)
      expect(result.points.first[:upper]).to be >= result.points.first[:value]
      expect(result.points.first[:lower]).to be <= result.points.first[:value]
    end

    it "follows an increasing trend" do
      buckets = (0..19).to_h { |i| [ Date.new(2025, 6, 1) + i, (i + 1) * 10.0 ] }
      result = described_class.new(buckets: buckets, bucket: :day, as_of: Date.new(2025, 6, 20)).daily(horizon: 3)

      expect(result.points.first[:value]).to be > 180
      expect(result.points.last[:value]).to be >= result.points.first[:value]
    end

    it "reports low confidence for short history and handles empty buckets" do
      buckets = { as_of - 1 => 5.0 }
      result = described_class.new(buckets: buckets, bucket: :day, as_of: as_of).daily(horizon: 2)
      expect(result.confidence).to eq("low")
      expect(result.points.size).to eq(2)

      empty = described_class.new(buckets: {}, bucket: :day, as_of: as_of).daily(horizon: 2)
      expect(empty.points).to be_empty
    end
  end

  describe "monthly" do
    it "fits a linear regression and skips the current incomplete month" do
      buckets = (0...12).to_h { |i| [ Date.new(2024, 6, 1).advance(months: i), (i + 1) * 10.0 ] }
      buckets[Date.new(2025, 6, 1)] = 1.0 # current incomplete month, must be skipped

      result = described_class.new(buckets: buckets, bucket: :month, as_of: Date.new(2025, 6, 15)).monthly(horizon: 3)

      expect(result.method).to eq("linear_regression")
      expect(result.history_points).to eq(12)
      expect(result.confidence).to eq("medium")
      expect(result.points.first[:date]).to eq(Date.new(2025, 6, 1))
      expect(result.points.first[:value]).to be_within(1.0).of(130.0)
      expect(result.points.last[:value]).to be_within(1.0).of(150.0)
    end

    it "applies seasonal indices when at least 24 complete months are available" do
      buckets = {}
      start = Date.new(2023, 6, 1)
      24.times do |i|
        date = start.advance(months: i)
        buckets[date] = date.month == 1 ? 200.0 : 100.0
      end

      result = described_class.new(buckets: buckets, bucket: :month, as_of: Date.new(2025, 6, 30)).monthly(horizon: 12)

      expect(result.method).to eq("linear_regression_seasonal")
      expect(result.history_points).to eq(24)
      expect(result.confidence).to eq("high")
      january = result.points.find { |p| p[:date].month == 1 }
      non_january = result.points.find { |p| p[:date].month == 6 }
      expect(january[:value]).to be > non_january[:value] * 1.4
    end

    it "returns flat points for a single month" do
      buckets = { Date.new(2025, 5, 1) => 40.0 }
      result = described_class.new(buckets: buckets, bucket: :month, as_of: Date.new(2025, 6, 1)).monthly(horizon: 2)
      expect(result.points.map { |p| p[:value] }).to eq([ 40.0, 40.0 ])
      expect(result.confidence).to eq("low")
    end
  end
end
