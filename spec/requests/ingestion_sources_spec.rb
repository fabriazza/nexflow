require "rails_helper"

RSpec.describe "Ingestion sources", type: :request do
  let(:user) { create(:user) }
  before { sign_in user }

  it "creates a REST source, reveals the token once and rotates it" do
    post ingestion_sources_path, params: { ingestion_source: { name: "Gateway", kind: "rest", enabled: "1", config_json: '{"foo":"bar"}' } }

    source = user.ingestion_sources.last
    expect(response).to redirect_to(ingestion_source_path(source))
    expect(source.token_digest).to be_present
    expect(source.config).to eq({ "foo" => "bar" })

    follow_redirect!
    expect(response.body).to include("Gateway")
    token = response.body[/data-testid="source-token">([^<]+)</, 1]
    expect(token).to be_present
    expect(IngestionSource.find_by_token(token)).to eq(source)

    old_token = token
    post rotate_token_ingestion_source_path(source)
    follow_redirect!
    new_token = response.body[/data-testid="source-token">([^<]+)</, 1]
    expect(new_token).to be_present
    expect(new_token).not_to eq(old_token)
    expect(IngestionSource.find_by_token(old_token)).to be_nil
  end

  it "does not create a token for CSV sources" do
    post ingestion_sources_path, params: { ingestion_source: { name: "Backfill", kind: "csv", enabled: "1", config_json: "" } }
    source = user.ingestion_sources.last
    expect(source.token_digest).to be_nil
  end

  it "rejects invalid config JSON" do
    post ingestion_sources_path, params: { ingestion_source: { name: "Bad", kind: "rest", config_json: "{nope" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(user.ingestion_sources.count).to eq(0)
  end

  it "updates a source" do
    source = create(:ingestion_source, user: user, name: "Old")
    patch ingestion_source_path(source), params: { ingestion_source: { name: "New", enabled: "0", config_json: '{"a":1}' } }
    expect(response).to redirect_to(ingestion_source_path(source))
    expect(source.reload.name).to eq("New")
    expect(source.enabled).to be(false)
    expect(source.config).to eq({ "a" => 1 })
  end

  it "deletes a source" do
    source = create(:ingestion_source, user: user)
    expect { delete ingestion_source_path(source) }.to change(IngestionSource, :count).by(-1)
    expect(response).to redirect_to(ingestion_sources_path)
  end
end
