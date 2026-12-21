require "bigdecimal"

module Ingestion
  class ReadingUpserter
    Result = Struct.new(:accepted, :duplicates, :errors, keyword_init: true) do
      def status
        return "ok" if errors.empty?
        (accepted + duplicates).positive? ? "partial" : "error"
      end

      def to_h
        { accepted: accepted, duplicates: duplicates, errors: errors }
      end
    end

    def initialize(user:, source: nil, source_name: nil)
      @user = user
      @source = source
      @custom_source_name = source_name
    end

    # entries: array of hashes with :meter (slug or id), :at (ISO8601/Time), :value
    def call(entries, raw_payload: nil, dry_run: false)
      @accepted = 0
      @duplicates = 0
      @errors = []
      @touched_meters = {}

      entries.each_with_index do |entry, index|
        process_entry(entry, index, dry_run: dry_run)
      end

      persist_meter_timestamps unless dry_run

      result = Result.new(accepted: @accepted, duplicates: @duplicates, errors: @errors)
      if @source && !dry_run
        @source.record_event!(
          status: result.status,
          readings_count: @accepted,
          duplicates_count: @duplicates,
          error: @errors.first && @errors.first[:message],
          payload: raw_payload
        )
      end
      result
    end

    private

    def process_entry(entry, index, dry_run:)
      entry = normalize_entry(entry)
      meter = find_meter(entry[:meter])
      unless meter
        add_error(index, "unknown meter #{entry[:meter].inspect}")
        return
      end

      recorded_at = parse_time(entry[:at])
      unless recorded_at
        add_error(index, "invalid timestamp #{entry[:at].inspect}")
        return
      end

      value = parse_value(entry[:value])
      unless value
        add_error(index, "invalid value #{entry[:value].inspect}")
        return
      end

      if Consumption.exists?(meter_id: meter.id, recorded_at: recorded_at)
        @duplicates += 1
        return
      end

      @accepted += 1
      track_meter(meter, recorded_at, value)
      return if dry_run

      consumption = @user.consumptions.new(
        meter: meter,
        value: value,
        recorded_at: recorded_at,
        source: source_name,
        raw_payload: entry[:raw].is_a?(Hash) ? entry[:raw] : nil
      )
      unless consumption.save
        @accepted -= 1
        add_error(index, consumption.errors.full_messages.join(", "))
      end
    rescue ActiveRecord::RecordNotUnique
      @accepted -= 1
      @duplicates += 1
    end

    def normalize_entry(entry)
      entry = entry.to_h.symbolize_keys
      { meter: entry[:meter], at: entry[:at] || entry[:timestamp] || entry[:recorded_at], value: entry[:value], raw: entry[:raw] || entry }
    end

    def find_meter(key)
      return nil if key.blank?

      @user.meters.find_by(slug: key.to_s) ||
        (key.to_s.match?(/\A\d+\z/) ? @user.meters.find_by(id: key.to_i) : nil)
    end

    def parse_time(value)
      case value
      when Time, DateTime then value.in_time_zone
      when Date then Time.zone.local(value.year, value.month, value.day)
      when String then Time.zone.parse(value)
      else nil
      end
    rescue ArgumentError
      nil
    end

    def parse_value(value)
      decimal = BigDecimal(value.to_s)
      decimal.finite? && decimal >= 0 ? decimal : nil
    rescue ArgumentError, TypeError
      nil
    end

    def track_meter(meter, recorded_at, value)
      current = @touched_meters[meter.id]
      if current.nil? || recorded_at >= current[:at]
        @touched_meters[meter.id] = { at: recorded_at, value: value }
      end
    end

    def persist_meter_timestamps
      @touched_meters.each do |meter_id, attrs|
        meter = @user.meters.find_by(id: meter_id)
        next unless meter

        if meter.last_recorded_at.nil? || attrs[:at] >= meter.last_recorded_at
          meter.update_columns(last_recorded_at: attrs[:at], last_value: attrs[:value], updated_at: Time.current)
        end
      end
    end

    def add_error(index, message)
      @errors << { index: index, message: message }
    end

    def source_name
      return @custom_source_name.presence || "api" unless @source

      case @source.kind.to_s
      when "rest" then "api"
      when "knxnet_ip", "knx_bridge" then "knx"
      else @source.kind.to_s
      end
    end
  end
end
