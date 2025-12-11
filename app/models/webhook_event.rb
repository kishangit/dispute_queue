class WebhookEvent < ApplicationRecord
  validates :external_id, :dispute_external_id, :charge_external_id, :event_type, :occurred_at, presence: true
end
