require "csv"

module Ingestion
  class CsvImporter
    Result = Struct.new(:entries, :errors, keyword_init: true)

    def initialize(contents)
      @contents = contents.to_s
    end

    def call
      rows = CSV.parse(@contents, headers: false)
      entries = []
      errors = []

      rows.each_with_index do |row, index|
        next if row.all? { |cell| cell.to_s.strip.empty? }

        if index.zero? && header_row?(row)
          next
        end

        row_number = index + 1
        if row.size < 3
          errors << { row: row_number, message: "expected at least 3 columns (meter, recorded_at, value)" }
          next
        end

        meter, recorded_at, value = row[0], row[1], row[2]
        entries << { meter: meter.to_s.strip, at: recorded_at.to_s.strip, value: value.to_s.strip, row: row_number }
      end

      Result.new(entries: entries, errors: errors)
    rescue CSV::MalformedCSVError => e
      Result.new(entries: [], errors: [ { row: 0, message: "malformed CSV: #{e.message}" } ])
    end

    private

    def header_row?(row)
      first = row[0].to_s.strip.downcase
      %w[meter id slug].include?(first) && row[1].to_s.strip.downcase.match?(/date|time|at|recorded/)
    end
  end
end
