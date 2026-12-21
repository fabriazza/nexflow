class IngestionSource < ApplicationRecord
  KINDS = %w[rest webhook csv json knxnet_ip knx_bridge mqtt].freeze
  PUSH_KINDS = %w[rest webhook knx_bridge mqtt].freeze

  belongs_to :user
  has_many :ingestion_events, dependent: :destroy

  enum :kind, KINDS.index_with(&:itself), validate: true

  validates :name, presence: true
  validate :config_is_a_hash

  scope :enabled, -> { where(enabled: true) }

  attr_reader :token

  def generate_token!
    raw = SecureRandom.urlsafe_base64(32)
    update!(token_digest: self.class.digest_token(raw), token_hint: raw[0, 8])
    @token = raw
  end

  def token_possible?
    PUSH_KINDS.include?(kind)
  end

  def self.find_by_token(raw)
    return nil if raw.blank?

    enabled.find_by(token_digest: digest_token(raw))
  end

  def self.digest_token(raw)
    Digest::SHA256.hexdigest(raw.to_s)
  end

  def record_event!(status:, readings_count: 0, duplicates_count: 0, error: nil, payload: nil)
    update_columns(
      last_seen_at: Time.current,
      last_error: error.presence,
      updated_at: Time.current
    )
    ingestion_events.create!(
      status: status,
      readings_count: readings_count,
      duplicates_count: duplicates_count,
      error: error.presence,
      payload: truncate_payload(payload)
    )
  end

  private

  def config_is_a_hash
    errors.add(:config, :invalid) unless config.is_a?(Hash)
  end

  def truncate_payload(payload)
    return nil if payload.nil?

    json = payload.to_json
    json.bytesize > 2000 ? { truncated: json[0, 2000] } : JSON.parse(json)
  rescue JSON::GeneratorError
    { truncated: payload.to_s[0, 2000] }
  end
end
