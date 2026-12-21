require "json"

module Ingestion
  class JsonImporter
    Result = Struct.new(:entries, :errors, keyword_init: true)

    def initialize(contents)
      @contents = contents.to_s
    end

    def call
      parsed = JSON.parse(@contents)
      items = parsed.is_a?(Array) ? parsed : (parsed["readings"].is_a?(Array) ? parsed["readings"] : [])
      entries = []
      errors = []

      items.each_with_index do |item, index|
        unless item.is_a?(Hash)
          errors << { row: index + 1, message: "expected an object" }
          next
        end

        entries << {
          meter: item["meter"] || item["meter_id"] || item["slug"],
          at: item["at"] || item["timestamp"] || item["recorded_at"] || item["date"],
          value: item["value"],
          raw: item,
          row: index + 1
        }
      end

      if !parsed.is_a?(Array) && !(parsed.is_a?(Hash) && parsed["readings"].is_a?(Array))
        errors << { row: 0, message: "expected a JSON array of readings" }
      end

      Result.new(entries: entries, errors: errors)
    rescue JSON::ParserError => e
      Result.new(entries: [], errors: [ { row: 0, message: "invalid JSON: #{e.message}" } ])
    end
  end
end
