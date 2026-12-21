class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :consumptions, dependent: :destroy
  has_many :meters, dependent: :destroy
  has_many :ingestion_sources, dependent: :destroy
  has_many :tariffs, dependent: :destroy

  validates :full_name, presence: true
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }
  validates :currency, presence: true, format: { with: /\A[A-Z]{3}\z/ }

  before_validation :normalize_currency

  attr_reader :monitor_token

  def rotate_monitor_token!
    raw = SecureRandom.urlsafe_base64(32)
    update!(monitor_token_digest: self.class.digest_token(raw), monitor_token_hint: raw[0, 8])
    @monitor_token = raw
  end

  def self.find_by_monitor_token(raw)
    return nil if raw.blank?

    find_by(monitor_token_digest: digest_token(raw))
  end

  def self.digest_token(raw)
    Digest::SHA256.hexdigest(raw.to_s)
  end

  private

  def normalize_currency
    self.currency = (currency.presence || ENV.fetch("NEXFLOW_DEFAULT_CURRENCY", "EUR")).to_s.upcase
    self.locale = (locale.presence || I18n.default_locale).to_s
  end
end
