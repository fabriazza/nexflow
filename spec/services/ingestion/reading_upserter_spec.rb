require "rails_helper"

RSpec.describe Ingestion::ReadingUpserter do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let!(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "interval") }

  it "accepts readings, deduplicates on meter + timestamp and updates meter timestamps" do
    upserter = described_class.new(user: user, source_name: "csv")
    entries = [
      { meter: "electricity", at: "2025-01-10T10:00:00Z", value: 12.5 },
      { meter: "electricity", at: "2025-01-10T10:00:00Z", value: 12.5 },
      { meter: meter.id.to_s, at: "2025-01-11T10:00:00Z", value: "3.5" }
    ]

    result = upserter.call(entries)

    expect(result.accepted).to eq(2)
    expect(result.duplicates).to eq(1)
    expect(result.errors).to be_empty
    expect(result.status).to eq("ok")
    expect(meter.reload.last_recorded_at).to eq(Time.zone.parse("2025-01-11T10:00:00Z"))
    expect(meter.last_value).to eq(3.5)

    second = upserter.call(entries)
    expect(second.accepted).to eq(0)
    expect(second.duplicates).to eq(3)
  end

  it "reports unknown meters, bad timestamps and bad values" do
    result = described_class.new(user: user).call([
      { meter: "nope", at: "2025-01-10T10:00:00Z", value: 1 },
      { meter: "electricity", at: "not-a-date", value: 1 },
      { meter: "electricity", at: "2025-01-10T10:00:00Z", value: "-5" },
      { meter: "electricity", at: "2025-01-10T10:00:00Z", value: "abc" }
    ])

    expect(result.accepted).to eq(0)
    expect(result.errors.size).to eq(4)
    expect(result.status).to eq("error")
  end

  it "records an ingestion event when given a source and maps kind to consumption source" do
    source = create(:ingestion_source, user: user, kind: "rest")
    result = described_class.new(user: user, source: source).call([ { meter: "electricity", at: "2025-01-10T10:00:00Z", value: 5 } ])

    expect(result.accepted).to eq(1)
    expect(user.consumptions.last.source).to eq("api")
    event = source.ingestion_events.last
    expect(event.status).to eq("ok")
    expect(event.readings_count).to eq(1)
  end

  it "does not persist in dry run mode" do
    result = described_class.new(user: user, source_name: "csv").call(
      [ { meter: "electricity", at: "2025-01-10T10:00:00Z", value: 5 } ], dry_run: true
    )
    expect(result.accepted).to eq(1)
    expect(user.consumptions.count).to eq(0)
  end
end
