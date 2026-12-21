class IngestionEvent < ApplicationRecord
  STATUSES = %w[ok partial error].freeze

  belongs_to :ingestion_source

  validates :status, inclusion: { in: STATUSES }
end
