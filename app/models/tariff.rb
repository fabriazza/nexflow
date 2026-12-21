class Tariff < ApplicationRecord
  belongs_to :user
  belongs_to :utility_type

  validates :name, presence: true
  validates :currency, presence: true, format: { with: /\A[A-Z]{3}\z/ }
  validates :price_per_unit, numericality: { greater_than_or_equal_to: 0 }
  validates :fixed_charge_monthly, numericality: { greater_than_or_equal_to: 0 }
  validates :effective_from, presence: true
  validate :effective_to_after_effective_from
  validate :tier_brackets_format

  scope :effective_on, ->(date) {
    where("effective_from <= ?", date)
      .where("effective_to IS NULL OR effective_to >= ?", date)
  }

  def self.resolve(user:, utility_type:, date:)
    user.tariffs.where(utility_type_id: utility_type.id).effective_on(date).order(effective_from: :desc).first
  end

  private

  def effective_to_after_effective_from
    return if effective_to.blank? || effective_from.blank?
    errors.add(:effective_to, :greater_than_or_equal_to, count: effective_from) if effective_to < effective_from
  end

  def tier_brackets_format
    return if tier_brackets.blank?

    valid = tier_brackets.is_a?(Array) && tier_brackets.all? do |tier|
      next false unless tier.is_a?(Hash) && tier.key?("price")

      up_to = tier["up_to"]
      up_to_ok = up_to.nil? || (BigDecimal(up_to.to_s) >= 0 rescue false)
      price_ok = (BigDecimal(tier["price"].to_s) >= 0 rescue false)
      up_to_ok && price_ok
    end

    errors.add(:tier_brackets, :invalid) unless valid
  end
end
