require "rails_helper"

RSpec.describe IngestionSource, type: :model do
  it "generates a token stored as a digest and finds by token" do
    source = create(:ingestion_source)
    source.generate_token!

    expect(source.token).to be_present
    expect(source.token_digest).to eq(Digest::SHA256.hexdigest(source.token))
    expect(source.token_hint).to eq(source.token[0, 8])
    expect(described_class.find_by_token(source.token)).to eq(source)
    expect(described_class.find_by_token("nope")).to be_nil
    expect(described_class.find_by_token(nil)).to be_nil
  end

  it "does not find disabled sources by token" do
    source = create(:ingestion_source)
    source.generate_token!
    source.update!(enabled: false)
    expect(described_class.find_by_token(source.token)).to be_nil
  end

  it "records an event and updates last seen/error" do
    source = create(:ingestion_source)
    source.record_event!(status: "partial", readings_count: 2, duplicates_count: 1, error: "bad row", payload: { "a" => 1 })

    expect(source.reload.last_seen_at).to be_present
    expect(source.last_error).to eq("bad row")
    event = source.ingestion_events.last
    expect(event.status).to eq("partial")
    expect(event.readings_count).to eq(2)
    expect(event.duplicates_count).to eq(1)
    expect(event.payload).to eq({ "a" => 1 })
  end
end
