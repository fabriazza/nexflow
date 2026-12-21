class MqttSubscriberJob < ApplicationJob
  queue_as :default

  def perform(ingestion_source_id, max_messages: nil)
    source = IngestionSource.enabled.find_by(id: ingestion_source_id)
    return unless source

    Ingestion::MqttSubscriber.new(source, max_messages: max_messages).call
  rescue Ingestion::MqttSubscriber::Error => e
    source&.record_event!(status: "error", error: e.message)
  end
end
