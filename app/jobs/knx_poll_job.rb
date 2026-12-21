class KnxPollJob < ApplicationJob
  queue_as :default

  def perform
    IngestionSource.enabled.where(kind: "knxnet_ip").find_each do |source|
      interval = source.config.to_h["poll_interval_seconds"].to_i
      interval = 60 if interval <= 0
      next if source.last_seen_at.present? && source.last_seen_at > interval.seconds.ago

      begin
        Ingestion::KnxnetIpPoller.new(source).call
      rescue StandardError => e
        source.record_event!(status: "error", error: "KNX poll error: #{e.message}")
      end
    end
  end
end
