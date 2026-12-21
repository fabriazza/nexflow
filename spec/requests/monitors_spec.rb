require "rails_helper"

RSpec.describe "Monitors", type: :request do
  let(:user) { create(:user, locale: "en") }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "interval") }
  let(:token) do
    user.rotate_monitor_token!
    user.monitor_token
  end

  before do
    create(:tariff, user: user, utility_type: utility, price_per_unit: 0.25, fixed_charge_monthly: 5, effective_from: Date.new(2024, 1, 1))
    (0..40).each do |i|
      create(:consumption, meter: meter, value: 5 + (i % 4), recorded_at: (Date.current - i.days).in_time_zone + 12.hours)
    end
  end

  it "renders the monitor page with snapshot data and private headers" do
    get monitor_path(token)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-controller=\"monitor\"")
    expect(response.body).to include("Electricity")
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.headers["Referrer-Policy"]).to eq("no-referrer")
  end

  it "returns the JSON snapshot" do
    get monitor_data_path(token, format: :json)

    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body["locale"]).to eq("en")
    expect(body["utilities"].size).to eq(1)
    utility_data = body["utilities"].first
    expect(utility_data["slug"]).to eq("electricity")
    expect(utility_data["unit"]).to eq("kWh")
    expect(utility_data["charts"]["daily"]["x"].size).to eq(30)
    expect(utility_data["forecast_daily"].size).to eq(30)
    expect(utility_data["has_tariff"]).to be(true)
    expect(utility_data["cost"]).to be > 0
  end

  it "returns 404 for invalid tokens" do
    get monitor_path("bad-token")
    expect(response).to have_http_status(:not_found)

    get monitor_data_path("bad-token", format: :json)
    expect(response).to have_http_status(:not_found)
  end

  it "invalidates old URLs after token rotation" do
    get monitor_data_path(token, format: :json)
    expect(response).to have_http_status(:ok)

    user.rotate_monitor_token!
    get monitor_data_path(token, format: :json)
    expect(response).to have_http_status(:not_found)
  end

  it "serves a fullscreen manifest pointing at the monitor" do
    get monitor_manifest_path(token, format: :json)
    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body["display"]).to eq("fullscreen")
    expect(body["start_url"]).to eq(monitor_path(token))
    expect(body["theme_color"]).to eq("#07080a")
  end

  it "serves the PWA manifest and service worker" do
    get pwa_manifest_path(format: :json)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["theme_color"]).to eq("#07080a")

    get pwa_service_worker_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("monitor-snapshot")
  end
end
