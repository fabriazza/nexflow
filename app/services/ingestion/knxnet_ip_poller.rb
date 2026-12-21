module Ingestion
  class KnxnetIpPoller
    class Error < StandardError; end

    def initialize(source, client: nil)
      @source = source
      @config = (source.config || {}).to_h.stringify_keys
      @client_factory = client
    end

    def call
      host = @config["host"].presence
      addresses = @config["group_addresses"]
      raise Error, "KNX config requires host and group_addresses" if host.blank? || !addresses.is_a?(Array) || addresses.empty?

      client = @client_factory || KnxnetIpClient.new(
        host: host,
        port: @config["port"].presence || 3671,
        timeout: (@config["timeout"].presence || 2).to_f
      )

      client.connect!
      entries = []
      errors = []

      addresses.each do |mapping|
        mapping = mapping.to_h.stringify_keys
        address = mapping["address"]
        meter = mapping["meter"]
        dpt = mapping["dpt"]

        begin
          bytes = client.read(address)
          if bytes.nil?
            errors << { address: address, message: "no response for #{address}" }
            next
          end
          value = DptDecoder.decode(bytes, dpt)
          entries << { meter: meter, at: Time.current, value: value, raw: { address: address, dpt: dpt, bytes: bytes } }
        rescue DptDecoder::Error, KnxnetIpClient::Error => e
          errors << { address: address, message: e.message }
        end
      end

      upserter = ReadingUpserter.new(user: @source.user, source: @source)
      result = upserter.call(entries, raw_payload: { polled: addresses.map { |m| m["address"] } })
      errors.each { |e| @source.ingestion_events.create!(status: "error", error: "#{e[:address]}: #{e[:message]}") }
      result
    ensure
      client&.disconnect!
    end
  end
end
