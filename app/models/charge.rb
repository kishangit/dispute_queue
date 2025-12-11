class Charge < ApplicationRecord
  # Validations
  validates :external_id, presence: true, uniqueness: true
  validates :amount_cents, presence: true, numericality: { greater_than: 0 }
  validates :currency, presence: true

  # Associations
  has_many :disputes, dependent: :destroy

  # Money helper: Convert cents to dollars
  def amount
    amount_cents.to_f / 100
  end

  # Money helper: Format as currency string
  def amount_formatted
    "$#{format('%.2f', amount)}"
  end
end
