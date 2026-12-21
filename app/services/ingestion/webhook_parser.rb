module Ingestion
  # Maps arbitrary JSON payloads to normalized entries using dot paths in source config.
  class WebhookParser
    DEFAULTS = {
      "value_path" => "value",
      "at_path" => "at",
      "meter_path" => "meter"
    }.freeze

    def initialize(source)
      @config = (source.config || {}).to_h.stringify_keys
    end

    def call(payload)
      items = extract_items(payload)
      items.map { |item| parse_item(item) }
    end

    def self.dig(obj, path)
      return nil if path.blank?

      path.to_s.split(".").reduce(obj) do |current, key|
        case current
        when Hash
          if current.key?(key)
            current[key]
          elsif current.key?(key.to_i)
            current[key.to_i]
          end
        when Array
          key.match?(/\A\d+\z/) ? current[key.to_i] : nil
        end
      end
    end

    private

    def extract_items(payload)
      return payload if payload.is_a?(Array)

      if payload.is_a?(Hash)
        array_key = @config["array_key"].presence || "readings"
        array = payload[array_key]
        return array if array.is_a?(Array)

        array_path = @config["array_path"].presence
        if array_path
          dug = self.class.dig(payload, array_path)
          return dug if dug.is_a?(Array)
        end

        return [ payload ]
      end

      []
    end

    def parse_item(item)
      return { meter: nil, at: nil, value: nil, raw: item } unless item.is_a?(Hash)

      value_path = @config["value_path"].presence || DEFAULTS["value_path"]
      at_path = @config["at_path"].presence || DEFAULTS["at_path"]
      meter_path = @config["meter_path"].presence || DEFAULTS["meter_path"]

      at = self.class.dig(item, at_path)
      at = self.class.dig(item, @config["timestamp_path"]) if at.nil? && @config["timestamp_path"].present?
      at = self.class.dig(item, "timestamp") if at.nil? && at_path == "at"

      meter = self.class.dig(item, meter_path)

      if @config["address_path"].present? && @config["address_map"].is_a?(Hash)
        address = self.class.dig(item, @config["address_path"])
        meter = @config["address_map"][address.to_s] || meter
      end

      {
        meter: meter,
        at: at,
        value: self.class.dig(item, value_path),
        raw: item
      }
    end
  end
end
