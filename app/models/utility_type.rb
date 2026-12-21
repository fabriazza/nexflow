class UtilityType < ApplicationRecord
  has_many :meters, dependent: :restrict_with_error
  has_many :tariffs, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true
  validates :unit, presence: true
  validates :slug, uniqueness: true, allow_nil: true

  def display_name
    slug.present? ? I18n.t("utility_types.#{slug}", default: name) : name
  end
end
