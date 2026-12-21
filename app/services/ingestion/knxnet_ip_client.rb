require "socket"

module Ingestion
  # Minimal KNXnet/IP UDP tunneling client: connect, group read, disconnect.
  # cEMI frames are encoded/decoded by Ingestion::Cemi.
  class KnxnetIpClient
    class Error < StandardError; end

    CONNECT_REQUEST = 0x0205
    CONNECT_RESPONSE = 0x0206
    DISCONNECT_REQUEST = 0x0209
    TUNNELING_REQUEST = 0x0420
    TUNNELING_ACK = 0x0421
    ROUTING_INDICATION = 0x0530

    def initialize(host:, port: 3671, timeout: 2.0)
      @host = host
      @port = port.to_i
      @timeout = timeout.to_f
      @sequence = 0
      @channel_id = nil
    end

    attr_reader :channel_id

    def connect!
      @socket = UDPSocket.new
      @gateway = [ @host, @port ]
      send_packet(CONNECT_REQUEST, connect_body)

      received = wait_for(CONNECT_RESPONSE)
      raise Error, "no CONNECT_RESPONSE from #{@host}:#{@port}" unless received

      body = received[1]
      @channel_id = body.getbyte(0)
      status = body.getbyte(1)
      raise Error, "KNXnet/IP connect failed with status #{status}" unless status&.zero?

      endpoint = parse_hpai(body.byteslice(2, 8))
      @gateway = endpoint if endpoint
      true
    rescue Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH => e
      raise Error, "KNXnet/IP socket error: #{e.message}"
    end

    # Sends a GroupValueRead and waits for the matching L_Data.ind response.
    # Returns raw data bytes array or nil on timeout.
    def read(address)
      raise Error, "not connected" unless @socket && @channel_id

      cemi = build_cemi_read(address)
      packet = build_packet(TUNNELING_REQUEST, connection_header + cemi)
      send_raw(packet)

      wait_for_response(address)
    end

    def disconnect!
      return unless @socket

      if @channel_id
        body = [ @channel_id, 0 ].pack("CC") + zero_hpai
        send_packet(DISCONNECT_REQUEST, body) rescue nil
      end
      @socket.close unless @socket.closed?
    rescue IOError
      nil
    ensure
      @socket = nil
      @channel_id = nil
    end

    private

    def connection_header
      header = [ @channel_id, @sequence, 0, 0 ].pack("C4")
      @sequence = (@sequence + 1) % 256
      header
    end

    def connect_body
      zero_hpai + zero_hpai + [ 0x04, 0x04, 0x02, 0x00 ].pack("C4")
    end

    def zero_hpai
      [ 0x08, 0x01, 0, 0, 0, 0, 0, 0 ].pack("C8")
    end

    def parse_hpai(bytes)
      return nil unless bytes && bytes.bytesize >= 8

      protocol = bytes.getbyte(1)
      return nil unless protocol == 0x01

      ip = bytes.byteslice(2, 4).bytes.join(".")
      port = (bytes.getbyte(6) << 8) | bytes.getbyte(7)
      return nil if ip == "0.0.0.0" || port.zero?

      [ ip, port ]
    end

    def build_cemi_read(address)
      Cemi.read_frame(address)
    end

    def build_packet(service_type, body)
      total_length = 6 + body.bytesize
      [ 0x06, 0x10, service_type, total_length ].pack("CCnn") + body
    end

    def send_packet(service_type, body)
      send_raw(build_packet(service_type, body))
    end

    def send_raw(packet)
      @socket.send(packet, 0, @gateway[0], @gateway[1])
    end

    def wait_for(service_type)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + @timeout
      while (remaining = deadline - Process.clock_gettime(Process::CLOCK_MONOTONIC)).positive?
        packet = receive_packet(remaining)
        return nil unless packet

        if packet[:service_type] == service_type
          return [ packet[:service_type], packet[:body] ]
        end
      end
      nil
    end

    def wait_for_response(address)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + @timeout
      while (remaining = deadline - Process.clock_gettime(Process::CLOCK_MONOTONIC)).positive?
        packet = receive_packet(remaining)
        next unless packet

        next unless packet[:service_type] == TUNNELING_REQUEST

        body = packet[:body]
        cemi = body.byteslice(4..-1)
        next unless cemi && cemi.bytesize > 1

        if cemi.getbyte(0) == Cemi::L_DATA_IND
          send_tunneling_ack(body)
          decoded = Cemi.parse(cemi)
          next unless decoded
          next unless [ Cemi::OPCODE_RESPONSE, Cemi::OPCODE_WRITE ].include?(decoded[:opcode])
          return decoded[:data] if decoded[:address] == address
        end
      end
      nil
    end

    def send_tunneling_ack(body)
      ack_body = [ body.getbyte(0), body.getbyte(1), 0, 0 ].pack("C4")
      send_packet(TUNNELING_ACK, ack_body)
    rescue IOError, SystemCallError
      nil
    end

    def receive_packet(timeout)
      ready = IO.select([ @socket ], nil, nil, timeout)
      return nil unless ready

      data, _addr = @socket.recvfrom(2048)
      return nil if data.bytesize < 6

      header_length = data.getbyte(0)
      version = data.getbyte(1)
      return nil unless version == 0x10

      service_type = (data.getbyte(2) << 8) | data.getbyte(3)
      total_length = (data.getbyte(4) << 8) | data.getbyte(5)
      body = data.byteslice(header_length, total_length - header_length)
      { service_type: service_type, body: body }
    rescue IOError, SystemCallError
      nil
    end
  end
end
