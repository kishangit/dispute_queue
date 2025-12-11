class CaseAction < ApplicationRecord
  # Associations
  belongs_to :dispute
  belongs_to :actor, class_name: "User"

  # Validations
  validates :action, presence: true

  # Scopes
  scope :recent, -> { order(created_at: :desc) }
  scope :by_action_type, ->(action_type) { where(action: action_type) }

  # Helper to format the action for display
  def formatted_action
    "#{action.humanize} by #{actor.email}"
  end

  def has_details?
    details.present? && details != {}
  end
end
