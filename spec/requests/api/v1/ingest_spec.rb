require "rails_helper"

RSpec.describe "Api::V1 ingest webhook", type: :request do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let!(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "interval") }
  let(:source) do
    create(:ingestion_source, user: user, kind: "webhook", config: { "value_path" => "payload.kw", "at_path" => "ts", "meter_path" => "device" }).tap(&:generate_token!)
  end

  it "maps payload with dot paths and keeps an ingestion event" do
    post api_v1_ingest_path(source.token),
         params: { device: "electricity", ts: "2025-01-10T10:00:00Z", payload: { kw: 4.2 } }.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq("accepted" => 1, "duplicates" => 0, "errors" => [])
    expect(user.consumptions.last.value).to eq(4.2)
    expect(source.reload.last_seen_at).to be_present
    expect(source.ingestion_events.last.status).to eq("ok")
  end

  it "rejects unknown tokens" do
    post api_v1_ingest_path("nope"), params: "{}", headers: { "CONTENT_TYPE" => "application/json" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "rejects disabled sources" do
    source.update!(enabled: false)
    post api_v1_ingest_path(source.token), params: { device: "electricity", ts: "2025-01-10T10:00:00Z", payload: { kw: 1 } }.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "rejects non-push source kinds" do
    csv_source = create(:ingestion_source, user: user, kind: "csv").tap(&:generate_token!)
    post api_v1_ingest_path(csv_source.token), params: { device: "electricity", ts: "2025-01-10T10:00:00Z", payload: { kw: 1 } }.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }
    expect(response).to have_http_status(:unprocessable_content)
  end
end
