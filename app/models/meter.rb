class Meter < ApplicationRecord
  belongs_to :user
  belongs_to :utility_type
  has_many :consumptions, dependent: :destroy

  enum :reading_mode, { cumulative: "cumulative", interval: "interval" }, default: "cumulative", validate: true

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: { scope: :user_id },
                   format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/ }
  validates :unit, presence: true

  before_validation :assign_defaults

  scope :active, -> { where(active: true) }

  def to_param
    slug
  end

  private

  def assign_defaults
    self.slug = name.to_s.parameterize if slug.blank?
    self.unit = utility_type&.unit if unit.blank?
  end
end
