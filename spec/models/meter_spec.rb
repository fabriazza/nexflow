require "rails_helper"

RSpec.describe Meter, type: :model do
  it "generates a slug from the name and defaults to the utility unit" do
    utility = create(:utility_type, unit: "kWh")
    meter = Meter.new(user: create(:user), utility_type: utility, name: "Main electricity")
    expect(meter).to be_valid
    expect(meter.slug).to eq("main-electricity")
    expect(meter.unit).to eq("kWh")
    expect(meter.reading_mode).to eq("cumulative")
  end

  it "enforces slug uniqueness per user" do
    user = create(:user)
    create(:meter, user: user, slug: "gas")
    duplicate = build(:meter, user: user, slug: "gas")
    expect(duplicate).not_to be_valid
  end

  it "allows the same slug for different users" do
    create(:meter, slug: "gas")
    expect(build(:meter, slug: "gas")).to be_valid
  end

  it "validates reading_mode" do
    meter = build(:meter)
    meter.reading_mode = "weird"
    expect(meter).not_to be_valid
  end
end
