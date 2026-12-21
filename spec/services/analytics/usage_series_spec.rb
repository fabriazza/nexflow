require "rails_helper"

RSpec.describe Analytics::UsageSeries do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }

  it "buckets interval meter readings by day" do
    meter = create(:meter, user: user, utility_type: utility, reading_mode: "interval")
    create(:consumption, meter: meter, value: 5, recorded_at: Time.zone.local(2025, 1, 10, 8))
    create(:consumption, meter: meter, value: 7, recorded_at: Time.zone.local(2025, 1, 10, 20))
    create(:consumption, meter: meter, value: 3, recorded_at: Time.zone.local(2025, 1, 11, 12))

    result = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 10), to: Date.new(2025, 1, 11), bucket: :day).call
    buckets = result.first.buckets

    expect(buckets[Time.zone.local(2025, 1, 10)]).to eq(12)
    expect(buckets[Time.zone.local(2025, 1, 11)]).to eq(3)
    expect(buckets[Time.zone.local(2025, 1, 12)]).to be_nil
  end

  it "computes deltas for cumulative meters and skips negative resets" do
    meter = create(:meter, user: user, utility_type: utility, reading_mode: "cumulative")
    create(:consumption, meter: meter, value: 100, recorded_at: Time.zone.local(2025, 1, 1, 12))
    create(:consumption, meter: meter, value: 112, recorded_at: Time.zone.local(2025, 1, 2, 12))
    create(:consumption, meter: meter, value: 120, recorded_at: Time.zone.local(2025, 1, 3, 12))
    create(:consumption, meter: meter, value: 5, recorded_at: Time.zone.local(2025, 1, 4, 12))

    result = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 2), to: Date.new(2025, 1, 4), bucket: :day).call
    buckets = result.first.buckets

    expect(buckets[Time.zone.local(2025, 1, 2)]).to eq(12)
    expect(buckets[Time.zone.local(2025, 1, 3)]).to eq(8)
    expect(buckets[Time.zone.local(2025, 1, 4)]).to be_nil
  end

  it "aggregates monthly buckets" do
    meter = create(:meter, user: user, utility_type: utility, reading_mode: "interval")
    create(:consumption, meter: meter, value: 5, recorded_at: Time.zone.local(2025, 1, 10, 8))
    create(:consumption, meter: meter, value: 7, recorded_at: Time.zone.local(2025, 2, 10, 8))

    result = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 2, 28), bucket: :month).call
    buckets = result.first.buckets

    expect(buckets[Time.zone.local(2025, 1, 1)]).to eq(5)
    expect(buckets[Time.zone.local(2025, 2, 1)]).to eq(7)
  end

  it "builds bucket keys across the range" do
    keys = described_class.bucket_keys(from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 3), bucket: :day)
    expect(keys.map(&:to_date)).to eq([ Date.new(2025, 1, 1), Date.new(2025, 1, 2), Date.new(2025, 1, 3) ])
  end
end
