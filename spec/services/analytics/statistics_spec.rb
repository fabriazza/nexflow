require "rails_helper"

RSpec.describe Analytics::Statistics do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let(:meter) { create(:meter, user: user, utility_type: utility, reading_mode: "interval") }

  it "computes totals, average, peak and previous-period change" do
    create(:consumption, meter: meter, value: 10, recorded_at: Time.zone.local(2025, 1, 2, 12))
    create(:consumption, meter: meter, value: 20, recorded_at: Time.zone.local(2025, 1, 3, 12))
    create(:consumption, meter: meter, value: 15, recorded_at: Time.zone.local(2024, 12, 30, 12))

    stats = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 3)).call.first

    expect(stats[:utility_type]).to eq(utility)
    expect(stats[:total]).to eq(30)
    expect(stats[:average_daily]).to eq(10)
    expect(stats[:peak]).to eq(20)
    expect(stats[:previous_total]).to eq(15)
    expect(stats[:change_percent]).to eq(100.0)
    expect(stats[:readings_count]).to eq(2)
  end

  it "returns nil change when previous period has no usage" do
    create(:consumption, meter: meter, value: 10, recorded_at: Time.zone.local(2025, 1, 2, 12))
    stats = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 3)).call.first
    expect(stats[:change_percent]).to be_nil
  end

  it "returns empty statistics for meters without readings" do
    expect(described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 3)).call).to be_empty
  end
end
