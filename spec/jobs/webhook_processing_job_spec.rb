require "rails_helper"

RSpec.describe WebhookProcessingJob, type: :job do
  # Configuring Sidekiq to run jobs inline during tests
  before do
    Sidekiq::Testing.inline!
  end

  let(:base_payload) do
    {
      "charge_external_id" => "charge_123",
      "dispute_external_id" => "dispute_456",
      "amount" => 5000,
      "currency" => "USD",
      "status" => "open",
      "event_type" => "dispute.opened",
      "occurred_at" => Time.current.iso8601
    }
  end

  describe "idempotency" do
    it "does not process the same webhook event twice" do
      # First processing of the webhook event
      expect {
        WebhookProcessingJob.new.perform(base_payload)
      }.to change { WebhookEvent.count }.by(1)
        .and change { Charge.count }.by(1)
        .and change { Dispute.count }.by(1)

      initial_webhook_count = WebhookEvent.count
      initial_charge_count = Charge.count
      initial_dispute_count = Dispute.count
      initial_case_action_count = CaseAction.count

      # Second processing with same event
      WebhookProcessingJob.new.perform(base_payload)

      # Verifying no new records were created
      expect(WebhookEvent.count).to eq(initial_webhook_count)
      expect(Charge.count).to eq(initial_charge_count)
      expect(Dispute.count).to eq(initial_dispute_count)
      expect(CaseAction.count).to eq(initial_case_action_count)
    end

    it "creates WebhookEvent record for idempotency tracking" do
      WebhookProcessingJob.new.perform(base_payload)

      event = WebhookEvent.last
      expect(event.external_id).to eq("dispute_456")
      expect(event.dispute_external_id).to eq("dispute_456")
      expect(event.charge_external_id).to eq("charge_123")
      expect(event.event_type).to eq("dispute.opened")
      expect(event.payload).to be_present
    end

    it "handles duplicate events with same external_id, event_type, and occurred_at" do
      occurred_at = Time.current
      payload1 = base_payload.merge("occurred_at" => occurred_at.iso8601)
      payload2 = base_payload.merge("occurred_at" => occurred_at.iso8601)

      # Processing the first event
      WebhookProcessingJob.new.perform(payload1)
      initial_count = Dispute.count

      # Processing the duplicate event
      WebhookProcessingJob.new.perform(payload2)

      # Verifying no duplicate records were created
      expect(Dispute.count).to eq(initial_count)
      expect(WebhookEvent.count).to eq(1)
    end

    it "allows different events with same external_id but different event_type" do
      occurred_at = Time.current
      opened_payload = base_payload.merge(
        "event_type" => "dispute.opened",
        "occurred_at" => occurred_at.iso8601
      )
      updated_payload = base_payload.merge(
        "event_type" => "dispute.updated",
        "status" => "needs_evidence",
        "occurred_at" => (occurred_at + 1.hour).iso8601
      )

      # Processing the opened event
      WebhookProcessingJob.new.perform(opened_payload)
      expect(WebhookEvent.count).to eq(1)

      # Processing the updated event (different event_type)
      WebhookProcessingJob.new.perform(updated_payload)
      expect(WebhookEvent.count).to eq(2)
      expect(Dispute.last.status).to eq("needs_evidence")
    end
  end

  describe "charge and dispute creation" do
    it "creates a new charge if it doesn't exist" do
      expect {
        WebhookProcessingJob.new.perform(base_payload)
      }.to change { Charge.count }.by(1)

      charge = Charge.last
      expect(charge.external_id).to eq("charge_123")
      expect(charge.amount_cents).to eq(5000)
      expect(charge.currency).to eq("USD")
    end

    it "uses existing charge if it already exists" do
      existing_charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 10000,
        currency: "USD"
      )

      expect {
        WebhookProcessingJob.new.perform(base_payload)
      }.not_to change { Charge.count }

      # Verifying the existing charge was not updated
      existing_charge.reload
      expect(existing_charge.amount_cents).to eq(10000)
    end

    it "creates a new dispute if it doesn't exist" do
      expect {
        WebhookProcessingJob.new.perform(base_payload)
      }.to change { Dispute.count }.by(1)

      dispute = Dispute.last
      expect(dispute.external_id).to eq("dispute_456")
      expect(dispute.status).to eq("open")
      expect(dispute.amount_cents).to eq(5000)
      expect(dispute.currency).to eq("USD")
      expect(dispute.opened_at).to be_present
    end

    it "sets opened_at when dispute is first created" do
      occurred_at = Time.current
      payload = base_payload.merge("occurred_at" => occurred_at.iso8601)

      WebhookProcessingJob.new.perform(payload)

      dispute = Dispute.last
      expect(dispute.opened_at).to be_within(1.second).of(occurred_at)
    end

    it "updates existing dispute with new status" do
      charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_456",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )

      updated_payload = base_payload.merge(
        "status" => "needs_evidence",
        "event_type" => "dispute.updated"
      )

      WebhookProcessingJob.new.perform(updated_payload)

      dispute.reload
      expect(dispute.status).to eq("needs_evidence")
    end
  end

  describe "out-of-order event handling" do
    it "ignores events older than the last processed event" do
      charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_456",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )

      # Setting last_processed_at to a recent time
      dispute.update!(
        external_payload: {
          "last_occurred_at" => 1.hour.ago.iso8601,
          "last_event_type" => "dispute.updated"
        }
      )

      # Trying to process an older event
      old_payload = base_payload.merge(
        "status" => "needs_evidence",
        "event_type" => "dispute.updated",
        "occurred_at" => 2.hours.ago.iso8601
      )

      initial_status = dispute.status
      WebhookProcessingJob.new.perform(old_payload)

      dispute.reload
      # Verifying the status did not change because the event was out-of-order
      expect(dispute.status).to eq(initial_status)
    end

    it "processes events newer than the last processed event" do
      charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_456",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )

      # Setting last_processed_at to an old time
      dispute.update!(
        external_payload: {
          "last_occurred_at" => 2.hours.ago.iso8601,
          "last_event_type" => "dispute.updated"
        }
      )

      # Processing a newer event
      new_payload = base_payload.merge(
        "status" => "needs_evidence",
        "event_type" => "dispute.updated",
        "occurred_at" => 1.hour.ago.iso8601
      )

      WebhookProcessingJob.new.perform(new_payload)

      dispute.reload
      expect(dispute.status).to eq("needs_evidence")
    end
  end

  describe "event type handling" do
    it "handles dispute.opened event" do
      payload = base_payload.merge("event_type" => "dispute.opened")

      WebhookProcessingJob.new.perform(payload)

      dispute = Dispute.last
      expect(dispute.opened_at).to be_present
      expect(dispute.status).to eq("open")
    end

    it "handles dispute.updated event" do
      charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_456",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )

      payload = base_payload.merge(
        "event_type" => "dispute.updated",
        "status" => "needs_evidence"
      )

      WebhookProcessingJob.new.perform(payload)

      dispute.reload
      expect(dispute.status).to eq("needs_evidence")
    end

    it "handles dispute.closed event and sets closed_at" do
      charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_456",
        status: "awaiting_decision",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )

      occurred_at = Time.current
      payload = base_payload.merge(
        "event_type" => "dispute.closed",
        "status" => "won",
        "occurred_at" => occurred_at.iso8601
      )

      WebhookProcessingJob.new.perform(payload)

      dispute.reload
      expect(dispute.status).to eq("won")
      expect(dispute.closed_at).to be_present
      expect(dispute.closed_at).to be_within(1.second).of(occurred_at)
    end
  end

  describe "case action creation" do
    it "creates a case action for audit trail" do
      expect {
        WebhookProcessingJob.new.perform(base_payload)
      }.to change { CaseAction.count }.by(1)

      case_action = CaseAction.last
      expect(case_action.dispute).to eq(Dispute.last)
      expect(case_action.action).to eq("dispute.opened")
      expect(case_action.note).to eq("open")
      expect(case_action.details).to be_present
    end

    it "uses system actor for case actions" do
      WebhookProcessingJob.new.perform(base_payload)

      case_action = CaseAction.last
      expect(case_action.actor.email).to eq("system@webhooks.local")
      expect(case_action.actor.admin?).to be true
    end
  end

  describe "external_payload persistence" do
    it "stores last_occurred_at in dispute external_payload" do
      occurred_at = Time.current
      payload = base_payload.merge("occurred_at" => occurred_at.iso8601)

      WebhookProcessingJob.new.perform(payload)

      dispute = Dispute.last
      expect(dispute.external_payload["last_occurred_at"]).to eq(occurred_at.iso8601)
      expect(dispute.external_payload["last_event_type"]).to eq("dispute.opened")
    end

    it "updates last_occurred_at when processing newer events" do
      charge = Charge.create!(
        external_id: "charge_123",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_456",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )

      first_time = 2.hours.ago
      second_time = 1.hour.ago

      # First event
      payload1 = base_payload.merge("occurred_at" => first_time.iso8601)
      WebhookProcessingJob.new.perform(payload1)

      dispute.reload
      expect(dispute.external_payload["last_occurred_at"]).to eq(first_time.iso8601)

      # Second event (newer)
      payload2 = base_payload.merge(
        "occurred_at" => second_time.iso8601,
        "event_type" => "dispute.updated"
      )
      WebhookProcessingJob.new.perform(payload2)

      dispute.reload
      expect(dispute.external_payload["last_occurred_at"]).to eq(second_time.iso8601)
    end
  end

  describe "error handling" do
    it "raises error for invalid occurred_at timestamp" do
      invalid_payload = base_payload.merge("occurred_at" => "invalid-timestamp")

      expect {
        WebhookProcessingJob.new.perform(invalid_payload)
      }.to raise_error(ArgumentError, /Invalid occurred_at timestamp/)
    end

    it "does not create records when validation fails" do
      invalid_payload = base_payload.merge("occurred_at" => "invalid-timestamp")

      initial_webhook_count = WebhookEvent.count
      initial_charge_count = Charge.count
      initial_dispute_count = Dispute.count

      begin
        WebhookProcessingJob.new.perform(invalid_payload)
      rescue ArgumentError
        # Expected error
      end

      # Verifying no records were created
      expect(WebhookEvent.count).to eq(initial_webhook_count)
      expect(Charge.count).to eq(initial_charge_count)
      expect(Dispute.count).to eq(initial_dispute_count)
    end
  end
end
