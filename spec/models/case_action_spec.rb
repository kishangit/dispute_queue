require "rails_helper"

RSpec.describe CaseAction, type: :model do
  let(:user) do
    User.create!(
      email: "test@example.com",
      password: "password123",
      role: :reviewer,
      time_zone: "UTC"
    )
  end

  let(:charge) do
    Charge.create!(
      external_id: "charge_#{SecureRandom.hex(4)}",
      amount_cents: 5000,
      currency: "USD"
    )
  end

  let(:dispute) do
    Dispute.create!(
      charge: charge,
      external_id: "dispute_#{SecureRandom.hex(4)}",
      status: "open",
      amount_cents: 5000,
      currency: "USD",
      opened_at: Time.current
    )
  end

  describe "validations" do
    it "requires action" do
      case_action = CaseAction.new(dispute: dispute, actor: user)
      expect(case_action).not_to be_valid
      expect(case_action.errors[:action]).to include("can't be blank")
    end
  end

  describe "associations" do
    it "belongs to dispute" do
      case_action = CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "status_change"
      )
      expect(case_action.dispute).to eq(dispute)
    end

    it "belongs to actor (User)" do
      case_action = CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "status_change"
      )
      expect(case_action.actor).to eq(user)
    end
  end

  describe "scopes" do
    let!(:old_action) do
      CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "old_action",
        created_at: 2.days.ago
      )
    end

    let!(:recent_action) do
      CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "recent_action",
        created_at: 1.hour.ago
      )
    end

    describe ".recent" do
      it "orders by created_at descending" do
        recent = CaseAction.recent
        expect(recent.first).to eq(recent_action)
        expect(recent.last).to eq(old_action)
      end
    end

    describe ".by_action_type" do
      let!(:status_change) do
        CaseAction.create!(
          dispute: dispute,
          actor: user,
          action: "status_change"
        )
      end

      let!(:evidence_added) do
        CaseAction.create!(
          dispute: dispute,
          actor: user,
          action: "evidence_added"
        )
      end

      it "filters by action type" do
        status_changes = CaseAction.by_action_type("status_change")
        expect(status_changes).to include(status_change)
        expect(status_changes).not_to include(evidence_added)
      end
    end
  end

  describe "helper methods" do
    describe "#formatted_action" do
      it "formats action with actor email" do
        case_action = CaseAction.create!(
          dispute: dispute,
          actor: user,
          action: "status_change"
        )
        expect(case_action.formatted_action).to eq("Status change by #{user.email}")
      end
    end

    describe "#has_details?" do
      it "returns true when details are present" do
        case_action = CaseAction.create!(
          dispute: dispute,
          actor: user,
          action: "status_change",
          details: { from_status: "open", to_status: "needs_evidence" }
        )
        expect(case_action.has_details?).to be true
      end

      it "returns false when details are empty" do
        case_action = CaseAction.create!(
          dispute: dispute,
          actor: user,
          action: "status_change",
          details: {}
        )
        expect(case_action.has_details?).to be false
      end

      it "returns false when details are nil" do
        case_action = CaseAction.create!(
          dispute: dispute,
          actor: user,
          action: "status_change",
          details: nil
        )
        expect(case_action.has_details?).to be false
      end
    end
  end
end
