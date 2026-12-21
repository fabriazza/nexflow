require "rails_helper"

RSpec.describe "Ingestion importers" do
  describe Ingestion::CsvImporter do
    it "parses rows with an optional header" do
      result = described_class.new("meter,recorded_at,value\nelectricity,2025-01-10T10:00:00Z,2.5\ngas,2025-01-11T10:00:00Z,3\n").call
      expect(result.errors).to be_empty
      expect(result.entries.size).to eq(2)
      expect(result.entries.first[:meter]).to eq("electricity")
      expect(result.entries.first[:row]).to eq(2)
    end

    it "parses rows without header and flags short rows" do
      result = described_class.new("electricity,2025-01-10T10:00:00Z,2.5\nbad\n").call
      expect(result.entries.size).to eq(1)
      expect(result.errors.first[:row]).to eq(2)
    end
  end

  describe Ingestion::JsonImporter do
    it "parses array payloads" do
      result = described_class.new('[{"meter":"gas","at":"2025-01-10T10:00:00Z","value":4}]').call
      expect(result.errors).to be_empty
      expect(result.entries.first[:meter]).to eq("gas")
    end

    it "reports invalid JSON" do
      result = described_class.new("{nope").call
      expect(result.entries).to be_empty
      expect(result.errors.first[:message]).to include("invalid JSON")
    end
  end
end
