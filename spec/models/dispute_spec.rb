require "rails_helper"

RSpec.describe Dispute, type: :model do
  let(:charge) { Charge.create!(external_id: "charge_test_#{SecureRandom.hex(4)}", amount_cents: 5000, currency: "USD") }

  let(:open_dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_open_#{SecureRandom.hex(4)}",
      status: "open",
      amount_cents: 5000,
      currency: "USD",
      opened_at: 1.day.ago
    )
  end

  let(:needs_evidence_dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_needs_evidence_#{SecureRandom.hex(4)}",
      status: "needs_evidence",
      amount_cents: 5000,
      currency: "USD",
      opened_at: 2.days.ago
    )
  end

  let(:awaiting_decision_dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_awaiting_#{SecureRandom.hex(4)}",
      status: "awaiting_decision",
      amount_cents: 5000,
      currency: "USD",
      opened_at: 3.days.ago
    )
  end

  let(:won_dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_won_#{SecureRandom.hex(4)}",
      status: "won",
      amount_cents: 5000,
      currency: "USD",
      opened_at: 5.days.ago,
      closed_at: 1.day.ago
    )
  end

  let(:lost_dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_lost_#{SecureRandom.hex(4)}",
      status: "lost",
      amount_cents: 5000,
      currency: "USD",
      opened_at: 7.days.ago,
      closed_at: 2.days.ago
    )
  end

  describe "valid state transitions" do
    it "can transition from open to needs_evidence" do
      expect(open_dispute.can_transition_to?("needs_evidence")).to be true
      expect { open_dispute.transition_to!("needs_evidence") }.not_to raise_error
      expect(open_dispute.reload.status).to eq("needs_evidence")
    end

    it "can transition from needs_evidence to awaiting_decision" do
      expect(needs_evidence_dispute.can_transition_to?("awaiting_decision")).to be true
      expect { needs_evidence_dispute.transition_to!("awaiting_decision") }.not_to raise_error
      expect(needs_evidence_dispute.reload.status).to eq("awaiting_decision")
    end

    it "can transition from needs_evidence back to open" do
      expect(needs_evidence_dispute.can_transition_to?("open")).to be true
      expect { needs_evidence_dispute.transition_to!("open") }.not_to raise_error
      expect(needs_evidence_dispute.reload.status).to eq("open")
    end

    it "can transition from awaiting_decision to won" do
      expect(awaiting_decision_dispute.can_transition_to?("won")).to be true
      expect { awaiting_decision_dispute.transition_to!("won") }.not_to raise_error
      expect(awaiting_decision_dispute.reload.status).to eq("won")
    end

    it "can transition from awaiting_decision to lost" do
      expect(awaiting_decision_dispute.can_transition_to?("lost")).to be true
      expect { awaiting_decision_dispute.transition_to!("lost") }.not_to raise_error
      expect(awaiting_decision_dispute.reload.status).to eq("lost")
    end

    it "can transition from won to open with justification" do
      expect(won_dispute.can_transition_to?("open")).to be true
      expect { won_dispute.transition_to!("open", justification: "Reopening for review") }.not_to raise_error
      expect(won_dispute.reload.status).to eq("open")
      expect(won_dispute.closed_at).to be_nil
    end

    it "can transition from lost to open with justification" do
      expect(lost_dispute.can_transition_to?("open")).to be true
      expect { lost_dispute.transition_to!("open", justification: "Reopening for review") }.not_to raise_error
      expect(lost_dispute.reload.status).to eq("open")
      expect(lost_dispute.closed_at).to be_nil
    end
  end

  describe "invalid state transitions" do
    it "cannot transition from open to awaiting_decision" do
      expect(open_dispute.can_transition_to?("awaiting_decision")).to be false
      expect { open_dispute.transition_to!("awaiting_decision") }.to raise_error(ArgumentError)
    end

    it "cannot transition from open to won" do
      expect(open_dispute.can_transition_to?("won")).to be false
      expect { open_dispute.transition_to!("won") }.to raise_error(ArgumentError)
    end

    it "cannot transition from awaiting_decision to needs_evidence" do
      expect(awaiting_decision_dispute.can_transition_to?("needs_evidence")).to be false
      expect { awaiting_decision_dispute.transition_to!("needs_evidence") }.to raise_error(ArgumentError)
    end

    it "cannot transition from won to lost" do
      expect(won_dispute.can_transition_to?("lost")).to be false
      expect { won_dispute.transition_to!("lost") }.to raise_error(ArgumentError)
    end

    it "cannot transition to same status" do
      expect(open_dispute.can_transition_to?("open")).to be false
      expect { open_dispute.transition_to!("open") }.to raise_error(ArgumentError)
    end

    it "cannot transition to invalid status" do
      expect { open_dispute.transition_to!("invalid_status") }.to raise_error(ArgumentError)
    end
  end

  describe "justification requirement" do
    it "requires justification when reopening from won" do
      expect { won_dispute.transition_to!("open") }.to raise_error(ArgumentError, "Justification required to reopen dispute")
    end

    it "requires justification when reopening from lost" do
      expect { lost_dispute.transition_to!("open") }.to raise_error(ArgumentError, "Justification required to reopen dispute")
    end

    it "allows reopening with justification" do
      expect { won_dispute.transition_to!("open", justification: "New evidence found") }.not_to raise_error
      expect(won_dispute.reload.status).to eq("open")
    end
  end

  describe "timestamp updates" do
    it "sets opened_at when transitioning to open" do
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_new_#{SecureRandom.hex(4)}",
        status: "needs_evidence",
        amount_cents: 5000,
        currency: "USD"
      )
      dispute.update_column(:opened_at, nil)
      expect(dispute.reload.opened_at).to be_nil

      dispute.transition_to!("open")
      expect(dispute.reload.opened_at).not_to be_nil
    end

    it "sets closed_at when transitioning to won" do
      expect(awaiting_decision_dispute.closed_at).to be_nil
      awaiting_decision_dispute.transition_to!("won")
      expect(awaiting_decision_dispute.reload.closed_at).not_to be_nil
    end

    it "sets closed_at when transitioning to lost" do
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_new2_#{SecureRandom.hex(4)}",
        status: "awaiting_decision",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 1.day.ago
      )
      expect(dispute.closed_at).to be_nil
      dispute.transition_to!("lost")
      expect(dispute.reload.closed_at).not_to be_nil
    end

    it "clears closed_at when reopening from won" do
      expect(won_dispute.closed_at).not_to be_nil
      won_dispute.transition_to!("open", justification: "Reopening")
      expect(won_dispute.reload.closed_at).to be_nil
    end

    it "clears closed_at when reopening from lost" do
      expect(lost_dispute.closed_at).not_to be_nil
      lost_dispute.transition_to!("open", justification: "Reopening")
      expect(lost_dispute.reload.closed_at).to be_nil
    end
  end

  describe "helper methods" do
    describe "#closed?" do
      it "returns true for won status" do
        expect(won_dispute.closed?).to be true
      end

      it "returns true for lost status" do
        expect(lost_dispute.closed?).to be true
      end

      it "returns false for open status" do
        expect(open_dispute.closed?).to be false
      end

      it "returns false for needs_evidence status" do
        expect(needs_evidence_dispute.closed?).to be false
      end
    end

    describe "#open?" do
      it "returns true for open status" do
        expect(open_dispute.open?).to be true
      end

      it "returns false for non-open status" do
        expect(needs_evidence_dispute.open?).to be false
        expect(won_dispute.open?).to be false
      end
    end

    describe "#reopen!" do
      it "transitions to open with justification" do
        won_dispute.reopen!(justification: "New evidence")
        expect(won_dispute.reload.status).to eq("open")
        expect(won_dispute.closed_at).to be_nil
      end

      it "requires justification" do
        expect { won_dispute.reopen!(justification: nil) }.to raise_error(ArgumentError)
      end
    end

    describe "#can_transition_to?" do
      it "returns true for valid transitions" do
        expect(open_dispute.can_transition_to?("needs_evidence")).to be true
        expect(needs_evidence_dispute.can_transition_to?("awaiting_decision")).to be true
        expect(awaiting_decision_dispute.can_transition_to?("won")).to be true
      end

      it "returns false for invalid transitions" do
        expect(open_dispute.can_transition_to?("won")).to be false
        expect(open_dispute.can_transition_to?("awaiting_decision")).to be false
        expect(won_dispute.can_transition_to?("lost")).to be false
      end
    end
  end

  describe "money helpers" do
    it "converts amount_cents to amount in dollars" do
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_money_#{SecureRandom.hex(4)}",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: Time.current
      )
      expect(dispute.amount).to eq(50.0)
    end

    it "formats amount correctly" do
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_money2_#{SecureRandom.hex(4)}",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: Time.current
      )
      expect(dispute.amount_formatted).to eq("$50.00")
    end
  end

  describe "duration calculations" do
    it "calculates duration in seconds for closed disputes" do
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_duration_#{SecureRandom.hex(4)}",
        status: "won",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 2.days.ago,
        closed_at: 1.day.ago
      )
      expect(dispute.duration_in_seconds).to be_within(100).of(86400) # ~1 day in seconds
    end

    it "calculates duration in days for closed disputes" do
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_duration2_#{SecureRandom.hex(4)}",
        status: "won",
        amount_cents: 5000,
        currency: "USD",
        opened_at: 2.days.ago,
        closed_at: 1.day.ago
      )
      expect(dispute.duration_in_days).to be_within(0.1).of(1.0)
    end

    it "returns nil for open disputes" do
      expect(open_dispute.duration_in_seconds).to be_nil
      expect(open_dispute.duration_in_days).to be_nil
    end
  end
end
