require "rails_helper"

RSpec.describe WebhookEvent, type: :model do
  describe "validations" do
    it "requires external_id" do
      event = WebhookEvent.new(
        dispute_external_id: "dispute_123",
        charge_external_id: "charge_123",
        event_type: "dispute.opened",
        occurred_at: Time.current
      )
      expect(event).not_to be_valid
      expect(event.errors[:external_id]).to include("can't be blank")
    end

    it "requires dispute_external_id" do
      event = WebhookEvent.new(
        external_id: "event_123",
        charge_external_id: "charge_123",
        event_type: "dispute.opened",
        occurred_at: Time.current
      )
      expect(event).not_to be_valid
      expect(event.errors[:dispute_external_id]).to include("can't be blank")
    end

    it "requires charge_external_id" do
      event = WebhookEvent.new(
        external_id: "event_123",
        dispute_external_id: "dispute_123",
        event_type: "dispute.opened",
        occurred_at: Time.current
      )
      expect(event).not_to be_valid
      expect(event.errors[:charge_external_id]).to include("can't be blank")
    end

    it "requires event_type" do
      event = WebhookEvent.new(
        external_id: "event_123",
        dispute_external_id: "dispute_123",
        charge_external_id: "charge_123",
        occurred_at: Time.current
      )
      expect(event).not_to be_valid
      expect(event.errors[:event_type]).to include("can't be blank")
    end

    it "requires occurred_at" do
      event = WebhookEvent.new(
        external_id: "event_123",
        dispute_external_id: "dispute_123",
        charge_external_id: "charge_123",
        event_type: "dispute.opened"
      )
      expect(event).not_to be_valid
      expect(event.errors[:occurred_at]).to include("can't be blank")
    end

    it "is valid with all required fields" do
      event = WebhookEvent.new(
        external_id: "event_123",
        dispute_external_id: "dispute_123",
        charge_external_id: "charge_123",
        event_type: "dispute.opened",
        occurred_at: Time.current,
        payload: { test: "data" }
      )
      expect(event).to be_valid
    end
  end

  describe "idempotency" do
    it "allows storing payload for idempotency checks" do
      payload = {
        charge_external_id: "charge_123",
        dispute_external_id: "dispute_456",
        amount: 5000,
        currency: "USD",
        status: "open",
        event_type: "dispute.opened",
        occurred_at: Time.current.iso8601
      }

      event = WebhookEvent.create!(
        external_id: "dispute_456",
        dispute_external_id: "dispute_456",
        charge_external_id: "charge_123",
        event_type: "dispute.opened",
        occurred_at: Time.current,
        payload: payload
      )

      # Payload keys are stringified when stored in JSONB
      expect(event.reload.payload).to eq(payload.deep_stringify_keys)
    end
  end
end
