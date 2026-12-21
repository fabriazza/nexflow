require "rails_helper"

RSpec.describe Analytics::Costs do
  let(:user) { create(:user, currency: "EUR") }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let(:meter) { create(:meter, user: user, utility_type: utility, reading_mode: "interval") }

  it "calculates flat price plus fixed monthly charge for a full month" do
    create(:tariff, user: user, utility_type: utility, currency: "EUR", price_per_unit: 0.25, fixed_charge_monthly: 10, effective_from: Date.new(2024, 1, 1))
    create(:consumption, meter: meter, value: 100, recorded_at: Time.zone.local(2025, 1, 10, 12))

    cost = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 31)).call.first

    expect(cost[:has_tariff]).to be(true)
    expect(cost[:currency]).to eq("EUR")
    expect(cost[:total]).to eq(35.0)
  end

  it "applies tier brackets to monthly usage" do
    create(:tariff, user: user, utility_type: utility, price_per_unit: 0.30, fixed_charge_monthly: 0,
                    tier_brackets: [ { "up_to" => 100, "price" => 0.20 }, { "up_to" => nil, "price" => 0.30 } ],
                    effective_from: Date.new(2024, 1, 1))
    create(:consumption, meter: meter, value: 150, recorded_at: Time.zone.local(2025, 1, 10, 12))

    cost = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 31)).call.first
    expect(cost[:total]).to eq(35.0)
  end

  it "pro-rates fixed charges for partial months" do
    create(:tariff, user: user, utility_type: utility, price_per_unit: 0, fixed_charge_monthly: 31, effective_from: Date.new(2024, 1, 1))
    create(:consumption, meter: meter, value: 1, recorded_at: Time.zone.local(2025, 1, 10, 12))

    cost = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 15)).call.first
    expect(cost[:total]).to eq(15.0)
  end

  it "flags missing tariffs" do
    create(:consumption, meter: meter, value: 10, recorded_at: Time.zone.local(2025, 1, 10, 12))
    cost = described_class.new(meters: [ meter ], from: Date.new(2025, 1, 1), to: Date.new(2025, 1, 31)).call.first
    expect(cost[:has_tariff]).to be(false)
    expect(cost[:total]).to eq(0)
  end
end
