require "rails_helper"

RSpec.describe Ingestion::MqttSubscriber do
  let(:user) { create(:user) }
  let(:utility) { create(:utility_type, name: "Electricity", slug: "electricity", unit: "kWh") }
  let!(:meter) { create(:meter, user: user, utility_type: utility, slug: "electricity", reading_mode: "interval") }

  class FakeMqttClient
    def initialize(messages)
      @messages = messages
    end

    def get(topic)
      @messages.each { |message| yield topic, message }
    end
  end

  it "raises when no broker URL is configured" do
    source = build(:ingestion_source, user: user, kind: "mqtt", config: {})
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("NEXFLOW_MQTT_URL").and_return(nil)
    expect { described_class.new(source).call }.to raise_error(described_class::Error)
  end

  it "ingests JSON messages through the webhook mapper" do
    source = create(:ingestion_source, user: user, kind: "mqtt", config: { "broker_url" => "mqtt://localhost:1883", "topic" => "nexflow/#" })
    client = FakeMqttClient.new([ '{"meter":"electricity","at":"2025-01-10T10:00:00Z","value":5.5}' ])

    results = described_class.new(source, client: client, max_messages: 1).call

    expect(results.size).to eq(1)
    expect(results.first.accepted).to eq(1)
    expect(user.consumptions.last.source).to eq("mqtt")
    expect(user.consumptions.last.value).to eq(5.5)
  end
end
