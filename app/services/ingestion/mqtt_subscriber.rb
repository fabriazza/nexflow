require "json"

module Ingestion
  # Optional MQTT adapter. Disabled unless a broker URL is configured.
  class MqttSubscriber
    class Error < StandardError; end

    def initialize(source, client: nil, max_messages: nil)
      @source = source
      @config = (source.config || {}).to_h.stringify_keys
      @client = client
      @max_messages = max_messages
    end

    def broker_url
      @config["broker_url"].presence || ENV["NEXFLOW_MQTT_URL"].presence
    end

    def call
      url = broker_url
      raise Error, "MQTT broker URL not configured" if url.blank?

      topic = @config["topic"].presence || "#"
      client = @client || connect(url)
      processed = 0
      results = []

      client.get(topic) do |_received_topic, payload|
        parsed = JSON.parse(payload)
        entries = WebhookParser.new(@source).call(parsed)
        results << ReadingUpserter.new(user: @source.user, source: @source).call(entries, raw_payload: parsed)
        processed += 1
        break if @max_messages && processed >= @max_messages
      rescue JSON::ParserError => e
        @source.record_event!(status: "error", error: "invalid JSON payload: #{e.message}", payload: payload.to_s)
      end

      results
    ensure
      client&.close if @client.nil? && client.respond_to?(:close)
    end

    private

    def connect(url)
      require "mqtt"
      MQTT::Client.connect(url)
    rescue LoadError
      raise Error, "mqtt gem is not available"
    end
  end
end
