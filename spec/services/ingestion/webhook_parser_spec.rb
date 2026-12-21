require "rails_helper"

RSpec.describe Ingestion::WebhookParser do
  it "maps dot paths from a single object" do
    source = build(:ingestion_source, kind: "webhook", config: { "value_path" => "data.kw", "at_path" => "ts", "meter_path" => "devices.0.meter" })
    entries = described_class.new(source).call({ "data" => { "kw" => 1.5 }, "ts" => "2025-01-10T10:00:00Z", "devices" => [ { "meter" => "electricity" } ] })

    expect(entries.size).to eq(1)
    expect(entries.first[:value]).to eq(1.5)
    expect(entries.first[:at]).to eq("2025-01-10T10:00:00Z")
    expect(entries.first[:meter]).to eq("electricity")
  end

  it "handles arrays and the readings key" do
    source = build(:ingestion_source, kind: "webhook", config: {})
    entries = described_class.new(source).call({ "readings" => [ { "meter" => "gas", "at" => "t1", "value" => 1 }, { "meter" => "gas", "at" => "t2", "value" => 2 } ] })
    expect(entries.map { |e| e[:value] }).to eq([ 1, 2 ])
  end

  it "maps KNX bridge addresses via address_map" do
    source = build(:ingestion_source, kind: "knx_bridge", config: {
      "address_path" => "address", "address_map" => { "1/2/3" => "electricity" },
      "value_path" => "value", "at_path" => "timestamp"
    })
    entries = described_class.new(source).call({ "address" => "1/2/3", "value" => 9.9, "timestamp" => "2025-01-10T10:00:00Z" })

    expect(entries.first[:meter]).to eq("electricity")
    expect(entries.first[:value]).to eq(9.9)
  end
end
