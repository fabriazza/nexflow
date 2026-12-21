require "rails_helper"

RSpec.describe "Tariffs", type: :request do
  let(:user) { create(:user) }
  let!(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  before { sign_in user }

  it "creates a tariff with tier brackets" do
    post tariffs_path, params: { tariff: {
      name: "Tiered", utility_type_id: utility.id, currency: "eur", price_per_unit: "0.3", fixed_charge_monthly: "5",
      effective_from: "2025-01-01", effective_to: "", tier_brackets_json: '[{"up_to":100,"price":0.2}]'
    } }

    expect(response).to redirect_to(tariffs_path)
    tariff = user.tariffs.last
    expect(tariff.currency).to eq("EUR")
    expect(tariff.tier_brackets).to eq([ { "up_to" => 100, "price" => 0.2 } ])
  end

  it "rejects invalid tier JSON" do
    post tariffs_path, params: { tariff: {
      name: "Bad", utility_type_id: utility.id, currency: "EUR", price_per_unit: "0.3",
      effective_from: "2025-01-01", tier_brackets_json: "{nope"
    } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.tariffs.count).to eq(0)
  end

  it "renders index and edits" do
    tariff = create(:tariff, user: user, utility_type: utility)
    get tariffs_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Standard")

    patch tariff_path(tariff), params: { tariff: { name: "Updated", price_per_unit: "0.5" } }
    expect(response).to redirect_to(tariffs_path)
    expect(tariff.reload.name).to eq("Updated")
    expect(tariff.price_per_unit).to eq(0.5)
  end

  it "deletes a tariff" do
    tariff = create(:tariff, user: user, utility_type: utility)
    expect { delete tariff_path(tariff) }.to change(Tariff, :count).by(-1)
    expect(response).to redirect_to(tariffs_path)
  end
end
