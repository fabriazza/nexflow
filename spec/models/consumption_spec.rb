require "rails_helper"

RSpec.describe Consumption, type: :model do
  let(:user) { create(:user) }
  let(:electricity) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let(:gas) { create(:utility_type, name: "Gas", slug: "gas", unit: "m³") }
  let(:electricity_meter) { create(:meter, user: user, utility_type: electricity, slug: "electricity") }
  let(:gas_meter) { create(:meter, user: user, utility_type: gas, slug: "gas") }

  describe "validations" do
    it "rejects negative values" do
      consumption = build(:consumption, meter: electricity_meter, value: -1)
      expect(consumption).not_to be_valid
    end

    it "allows zero values and multiple sources" do
      expect(build(:consumption, meter: electricity_meter, value: 0, source: "knx")).to be_valid
    end

    it "enforces uniqueness of recorded_at per meter" do
      time = Time.zone.local(2025, 1, 5, 12)
      create(:consumption, meter: electricity_meter, recorded_at: time)
      duplicate = build(:consumption, meter: electricity_meter, recorded_at: time)
      expect(duplicate).not_to be_valid
    end
  end

  describe "scopes" do
    it "filters by utility type, meter and date" do
      create(:consumption, meter: electricity_meter, recorded_at: Time.zone.local(2025, 1, 5, 12))
      create(:consumption, meter: gas_meter, recorded_at: Time.zone.local(2025, 2, 5, 12))

      expect(described_class.by_utility_type(electricity.id).count).to eq(1)
      expect(described_class.by_meter("gas").count).to eq(1)
      expect(described_class.from_date("2025-02-01").to_date("2025-02-28").count).to eq(1)
    end
  end
end
