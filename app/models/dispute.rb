class Dispute < ApplicationRecord
  # Associations
  belongs_to :charge
  has_many :case_actions, dependent: :destroy
  has_many :evidence, dependent: :destroy

  # Validations
  validates :external_id, presence: true, uniqueness: true
  validates :status, presence: true
  validates :amount_cents, presence: true, numericality: { greater_than: 0 }
  validates :currency, presence: true

  # State machine states
  STATES = %w[open needs_evidence awaiting_decision won lost].freeze

  # Scopes
  scope :by_status, ->(status) { where(status: status) }
  scope :opened_between, ->(start_date, end_date) { where(opened_at: start_date..end_date) }
  scope :recent, -> { order(opened_at: :desc) }
  scope :open, -> { where(status: "open") }
  scope :closed, -> { where(status: %w[won lost]) }

  def self.find_or_initialize_by_external_id(external_id, attributes = {})
    find_or_initialize_by(external_id: external_id) do |dispute|
      dispute.assign_attributes(attributes)
    end
  end

  def can_transition_to?(new_status)
    return false unless STATES.include?(new_status)
    return false if status == new_status

    case status
    when "open"
      %w[needs_evidence].include?(new_status)
    when "needs_evidence"
      %w[awaiting_decision open].include?(new_status)
    when "awaiting_decision"
      %w[won lost].include?(new_status)
    when "won", "lost"
      new_status == "open" # Can reopen with justification
    else
      false
    end
  end

  def transition_to!(new_status, justification: nil)
    raise ArgumentError, "Invalid status: #{new_status}" unless STATES.include?(new_status)
    raise ArgumentError, "Invalid transition from #{status} to #{new_status}" unless can_transition_to?(new_status)

    # Require justification when reopening from won/lost
    if %w[won lost].include?(status) && new_status == "open"
      raise ArgumentError, "Justification required to reopen dispute" if justification.blank?
    end

    old_status = status
    self.status = new_status

    # Update timestamps
    self.opened_at ||= Time.current if new_status == "open"
    self.closed_at = Time.current if %w[won lost].include?(new_status)
    self.closed_at = nil if new_status == "open" && %w[won lost].include?(old_status)

    save!
  end

  def reopen!(justification:)
    transition_to!("open", justification: justification)
  end

  def closed?
    %w[won lost].include?(status)
  end

  def open?
    status == "open"
  end

  # Money helpers
  def amount
    amount_cents.to_f / 100
  end

  def amount_formatted
    "$#{format('%.2f', amount)}"
  end

  # Duration calculation (for reporting)
  def duration_in_seconds
    return nil unless closed? && opened_at && closed_at
    (closed_at - opened_at).to_i
  end

  def duration_in_days
    return nil unless duration_in_seconds
    (duration_in_seconds / 86400.0).round(2)
  end
end
