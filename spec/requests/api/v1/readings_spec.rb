require "rails_helper"

RSpec.describe "Api::V1 readings", type: :request do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let!(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "interval") }
  let(:source) { create(:ingestion_source, user: user, kind: "rest").tap(&:generate_token!) }
  let(:headers) { { "Authorization" => "Bearer #{source.token}", "CONTENT_TYPE" => "application/json" } }

  it "rejects requests without a valid token" do
    post api_v1_readings_path, params: { readings: [] }.to_json, headers: { "CONTENT_TYPE" => "application/json" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "accepts readings and deduplicates retries" do
    payload = { readings: [ { meter: "electricity", at: "2025-01-10T10:00:00Z", value: 12.5 } ] }.to_json

    post api_v1_readings_path, params: payload, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq("accepted" => 1, "duplicates" => 0, "errors" => [])

    post api_v1_readings_path, params: payload, headers: headers
    expect(response.parsed_body).to eq("accepted" => 0, "duplicates" => 1, "errors" => [])

    expect(user.consumptions.count).to eq(1)
    expect(user.consumptions.last.source).to eq("api")
  end

  it "returns 422 when every reading is invalid" do
    post api_v1_readings_path, params: { readings: [ { meter: "missing", at: "2025-01-10T10:00:00Z", value: 1 } ] }.to_json, headers: headers
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["errors"].first["message"]).to include("unknown meter")
  end

  it "returns 400 when no readings are provided" do
    post api_v1_readings_path, params: { foo: "bar" }.to_json, headers: headers
    expect(response).to have_http_status(:bad_request)
  end

  it "returns 400 on malformed JSON" do
    post api_v1_readings_path, params: "{nope", headers: headers
    expect(response).to have_http_status(:bad_request)
  end

  it "lists meters with the token" do
    get api_v1_meters_path, headers: headers
    expect(response).to have_http_status(:ok)
    meters = response.parsed_body["meters"]
    expect(meters.first).to include("slug" => "electricity", "unit" => "kWh", "reading_mode" => "interval")
  end
end
