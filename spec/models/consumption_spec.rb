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

  describe "#calculate_statistics" do
    it "calculates statistics using actual data span (21 days between readings)" do
      consumptions = [
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 5, 12)),
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 15, 12)),
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 25, 12))
      ]

      stats = described_class.calculate_statistics(described_class.where(id: consumptions.map(&:id)))

      expect(stats[electricity.id][:total]).to eq(300)
      expect(stats[electricity.id][:average_daily]).to be_within(0.1).of(300.0 / 21)
      expect(stats[electricity.id][:max_peak]).to eq(100)
    end

    it "calculates statistics for multiple utility types" do
      consumptions = [
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 5, 12)),
        create(:consumption, meter: electricity_meter, value: 150, recorded_at: Time.zone.local(2025, 1, 15, 12)),
        create(:consumption, meter: gas_meter, value: 50, recorded_at: Time.zone.local(2025, 1, 10, 12)),
        create(:consumption, meter: gas_meter, value: 75, recorded_at: Time.zone.local(2025, 1, 20, 12))
      ]

      stats = described_class.calculate_statistics(described_class.where(id: consumptions.map(&:id)))

      expect(stats[electricity.id][:total]).to eq(250)
      expect(stats[electricity.id][:max_peak]).to eq(150)
      expect(stats[electricity.id][:average_daily]).to be_within(0.1).of(250.0 / 11)

      expect(stats[gas.id][:total]).to eq(125)
      expect(stats[gas.id][:max_peak]).to eq(75)
      expect(stats[gas.id][:average_daily]).to be_within(0.1).of(125.0 / 11)
    end

    it "handles empty consumptions collection" do
      expect(described_class.calculate_statistics(described_class.none)).to be_empty
    end
  end

  describe "#calculate_statistics_with_date_range" do
    it "calculates statistics using filter date range when params present (31 days)" do
      consumptions = [
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 5, 12)),
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 15, 12)),
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 25, 12))
      ]

      stats = described_class.calculate_statistics_with_date_range(
        described_class.where(id: consumptions.map(&:id)),
        "2025-01-01",
        "2025-01-31"
      )

      expect(stats[electricity.id][:total]).to eq(300)
      expect(stats[electricity.id][:average_daily]).to be_within(0.1).of(300.0 / 31)
    end

    it "falls back to data span when no filter params provided" do
      consumptions = [
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 5, 12)),
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 15, 12)),
        create(:consumption, meter: electricity_meter, value: 100, recorded_at: Time.zone.local(2025, 1, 25, 12))
      ]

      stats = described_class.calculate_statistics_with_date_range(
        described_class.where(id: consumptions.map(&:id)),
        nil,
        nil
      )

      expect(stats[electricity.id][:average_daily]).to be_within(0.1).of(300.0 / 21)
    end

    it "handles empty consumptions collection" do
      stats = described_class.calculate_statistics_with_date_range(described_class.none, "2025-01-01", "2025-01-31")
      expect(stats).to be_empty
    end
  end
end
