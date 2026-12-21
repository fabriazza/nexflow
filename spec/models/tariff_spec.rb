require "rails_helper"

RSpec.describe Tariff, type: :model do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type) }

  it "resolves the tariff in effect for a date" do
    old = create(:tariff, user: user, utility_type: utility, effective_from: Date.new(2024, 1, 1), effective_to: Date.new(2024, 12, 31))
    current = create(:tariff, user: user, utility_type: utility, effective_from: Date.new(2025, 1, 1))

    expect(described_class.resolve(user: user, utility_type: utility, date: Date.new(2024, 6, 1))).to eq(old)
    expect(described_class.resolve(user: user, utility_type: utility, date: Date.new(2025, 6, 1))).to eq(current)
    expect(described_class.resolve(user: user, utility_type: utility, date: Date.new(2023, 6, 1))).to be_nil
  end

  it "validates tier brackets" do
    tariff = build(:tariff, user: user, utility_type: utility, effective_from: Date.new(2025, 1, 1),
                            tier_brackets: [ { "up_to" => 100, "price" => 0.2 }, { "up_to" => nil, "price" => 0.3 } ])
    expect(tariff).to be_valid

    tariff.tier_brackets = [ { "up_to" => 100 } ]
    expect(tariff).not_to be_valid

    tariff.tier_brackets = [ { "up_to" => -1, "price" => 0.2 } ]
    expect(tariff).not_to be_valid
  end

  it "rejects effective_to before effective_from" do
    tariff = build(:tariff, user: user, utility_type: utility, effective_from: Date.new(2025, 1, 1), effective_to: Date.new(2024, 1, 1))
    expect(tariff).not_to be_valid
  end
end
