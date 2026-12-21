require "rails_helper"

RSpec.describe UtilityType, type: :model do
  it "validates name and unit" do
    expect(described_class.new(unit: "kWh")).not_to be_valid
    expect(described_class.new(name: "Custom")).not_to be_valid
  end

  it "uses the localized slug name when available" do
    utility = build(:utility_type, name: "Elettricità", slug: "electricity")
    I18n.with_locale(:it) { expect(utility.display_name).to eq("Elettricità") }
    I18n.with_locale(:en) { expect(utility.display_name).to eq("Electricity") }
  end

  it "falls back to name for custom utilities" do
    utility = build(:utility_type, name: "District heating", slug: nil)
    expect(utility.display_name).to eq("District heating")
  end
end
