require "rails_helper"

RSpec.describe "KNX ingestion" do
  describe Ingestion::DptDecoder do
    it "decodes DPT1, DPT5, DPT9, DPT13 and DPT14" do
      expect(described_class.decode([ 1 ], "1.001")).to eq(1)
      expect(described_class.decode([ 100 ], "5.001")).to eq(100)
      expect(described_class.decode([ 0x0C, 0x82 ], "9.001")).to eq(23.08)
      expect(described_class.decode([ 0xFF, 0xFF, 0xFF, 0xF6 ], "13.001")).to eq(-10)
      expect(described_class.decode([ 0x41, 0x20, 0x00, 0x00 ], "14.056")).to eq(10.0)
    end

    it "raises on unsupported DPT" do
      expect { described_class.decode([ 1 ], "99.001") }.to raise_error(Ingestion::DptDecoder::Error)
    end
  end

  describe Ingestion::Cemi do
    it "builds a GroupValueRead frame" do
      frame = described_class.read_frame("1/2/3")
      expect(frame.bytes.map { |b| format("%02x", b) }).to eq(%w[11 00 bc e0 00 00 0a 03 01 00 00])
    end

    it "parses a GroupValueResponse frame with a 2-byte DPT" do
      frame = %w[29 00 bc e0 00 00 0a 03 03 00 80 0c 82].map { |h| h.to_i(16) }.pack("C*")
      parsed = described_class.parse(frame)
      expect(parsed).to eq({ address: "1/2/3", opcode: 2, data: [ 0x0C, 0x82 ] })
    end
  end

  describe Ingestion::KnxnetIpPoller do
    let(:user) { create(:user) }
    let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
    let!(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "cumulative") }

    it "polls configured addresses and stores decoded readings" do
      source = create(:ingestion_source, user: user, kind: "knxnet_ip", config: {
        "host" => "192.168.1.10", "port" => 3671,
        "group_addresses" => [ { "address" => "1/2/3", "meter" => "electricity", "dpt" => "9.001" } ]
      })

      fake_client = instance_double(Ingestion::KnxnetIpClient)
      allow(fake_client).to receive(:connect!)
      allow(fake_client).to receive(:disconnect!)
      allow(fake_client).to receive(:read).with("1/2/3").and_return([ 0x0C, 0x82 ])

      result = described_class.new(source, client: fake_client).call

      expect(result.accepted).to eq(1)
      consumption = user.consumptions.last
      expect(consumption.value).to eq(23.08)
      expect(consumption.source).to eq("knx")
      expect(source.reload.last_error).to be_nil
    end

    it "records errors for missing config" do
      source = create(:ingestion_source, user: user, kind: "knxnet_ip", config: {})
      expect { described_class.new(source).call }.to raise_error(described_class::Error)
    end
  end
end

RSpec.describe Ingestion::KnxnetIpClient do
  it "performs a KNXnet/IP tunnel handshake and group read against a stub gateway" do
    server = UDPSocket.new
    server.bind("127.0.0.1", 0)
    port = server.addr[1]

    hpai = [ 0x08, 0x01, 127, 0, 0, 1 ].pack("C6") + [ port ].pack("n")

    thread = Thread.new do
      _connect, addr = server.recvfrom(2048)
      body = [ 1, 0 ].pack("CC") + hpai + [ 0x04, 0x04, 0x02, 0x00 ].pack("C4")
      packet = [ 0x06, 0x10, 0x0206, 6 + body.bytesize ].pack("CCnn") + body
      server.send(packet, 0, addr[3], addr[1])

      _read, addr2 = server.recvfrom(2048)
      cemi = %w[29 00 bc e0 00 00 0a 03 03 00 80 0c 82].map { |h| h.to_i(16) }.pack("C*")
      body2 = [ 1, 0, 0, 0 ].pack("C4") + cemi
      packet2 = [ 0x06, 0x10, 0x0420, 6 + body2.bytesize ].pack("CCnn") + body2
      server.send(packet2, 0, addr2[3], addr2[1])
    end

    client = described_class.new(host: "127.0.0.1", port: port, timeout: 1.0)
    client.connect!
    expect(client.channel_id).to eq(1)
    expect(client.read("1/2/3")).to eq([ 0x0C, 0x82 ])
    client.disconnect!
  ensure
    thread&.join(1)
    server&.close
  end
end
