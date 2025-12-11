require "rails_helper"

RSpec.describe User, type: :model do
  describe "Devise configuration" do
    it "is valid with valid attributes" do
      user = User.new(
        email: "test@example.com",
        password: "password123",
        role: :reviewer,
        time_zone: "UTC"
      )
      expect(user).to be_valid
    end

    it "requires email" do
      user = User.new(password: "password123", role: :reviewer)
      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it "requires unique email" do
      User.create!(
        email: "test@example.com",
        password: "password123",
        role: :reviewer,
        time_zone: "UTC"
      )
      user = User.new(
        email: "test@example.com",
        password: "password123",
        role: :reviewer
      )
      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it "requires password" do
      user = User.new(email: "test@example.com", role: :reviewer)
      expect(user).not_to be_valid
      expect(user.errors[:password]).to be_present
    end
  end

  describe "roles" do
    it "has read_only role" do
      user = User.create!(
        email: "readonly@example.com",
        password: "password123",
        role: :read_only,
        time_zone: "UTC"
      )
      expect(user.read_only?).to be true
      expect(user.reviewer?).to be false
      expect(user.admin?).to be false
    end

    it "has reviewer role" do
      user = User.create!(
        email: "reviewer@example.com",
        password: "password123",
        role: :reviewer,
        time_zone: "UTC"
      )
      expect(user.reviewer?).to be true
      expect(user.read_only?).to be false
      expect(user.admin?).to be false
    end

    it "has admin role" do
      user = User.create!(
        email: "admin@example.com",
        password: "password123",
        role: :admin,
        time_zone: "UTC"
      )
      expect(user.admin?).to be true
      expect(user.read_only?).to be false
      expect(user.reviewer?).to be false
    end
  end

  describe "associations" do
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

    it "has many case_actions" do
      case_action1 = CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "status_change"
      )
      case_action2 = CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "evidence_added"
      )

      expect(user.case_actions).to include(case_action1, case_action2)
    end

    it "destroys case_actions when user is destroyed" do
      case_action = CaseAction.create!(
        dispute: dispute,
        actor: user,
        action: "status_change"
      )

      expect { user.destroy }.to change { CaseAction.count }.by(-1)
      expect(CaseAction.find_by(id: case_action.id)).to be_nil
    end
  end

  describe "#time_zone_or_default" do
    it "returns time_zone when present" do
      user = User.create!(
        email: "test@example.com",
        password: "password123",
        role: :reviewer,
        time_zone: "America/New_York"
      )
      expect(user.time_zone_or_default).to eq("America/New_York")
    end

    it "returns UTC when time_zone is blank" do
      user = User.create!(
        email: "test@example.com",
        password: "password123",
        role: :reviewer,
        time_zone: ""
      )
      expect(user.time_zone_or_default).to eq("UTC")
    end

    it "uses default UTC when time_zone is not set" do
      # time_zone has NOT NULL constraint with default "UTC"
      user = User.create!(
        email: "test_default@example.com",
        password: "password123",
        role: :reviewer
      )
      expect(user.time_zone).to eq("UTC")
      expect(user.time_zone_or_default).to eq("UTC")
    end
  end
end
