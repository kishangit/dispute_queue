require "rails_helper"

RSpec.describe Charge, type: :model do
  describe "validations" do
    it "requires external_id" do
      charge = Charge.new(amount_cents: 5000, currency: "USD")
      expect(charge).not_to be_valid
      expect(charge.errors[:external_id]).to include("can't be blank")
    end

    it "requires unique external_id" do
      Charge.create!(external_id: "charge_123", amount_cents: 5000, currency: "USD")
      charge = Charge.new(external_id: "charge_123", amount_cents: 5000, currency: "USD")
      expect(charge).not_to be_valid
      expect(charge.errors[:external_id]).to include("has already been taken")
    end

    it "requires amount_cents" do
      charge = Charge.new(external_id: "charge_123", currency: "USD")
      expect(charge).not_to be_valid
      expect(charge.errors[:amount_cents]).to include("can't be blank")
    end

    it "requires amount_cents to be greater than 0" do
      charge = Charge.new(external_id: "charge_123", amount_cents: 0, currency: "USD")
      expect(charge).not_to be_valid
      expect(charge.errors[:amount_cents]).to be_present
    end

    it "has default currency of USD" do
      charge = Charge.new(external_id: "charge_123", amount_cents: 5000)
      expect(charge.currency).to eq("USD")
    end
  end

  describe "associations" do
    it "has many disputes" do
      charge = Charge.create!(external_id: "charge_123", amount_cents: 5000, currency: "USD")
      dispute1 = Dispute.create!(
        charge: charge,
        external_id: "dispute_1",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: Time.current
      )
      dispute2 = Dispute.create!(
        charge: charge,
        external_id: "dispute_2",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: Time.current
      )

      expect(charge.disputes).to include(dispute1, dispute2)
    end

    it "destroys associated disputes when charge is destroyed" do
      charge = Charge.create!(external_id: "charge_123", amount_cents: 5000, currency: "USD")
      dispute = Dispute.create!(
        charge: charge,
        external_id: "dispute_1",
        status: "open",
        amount_cents: 5000,
        currency: "USD",
        opened_at: Time.current
      )

      expect { charge.destroy }.to change { Dispute.count }.by(-1)
      expect(Dispute.find_by(id: dispute.id)).to be_nil
    end
  end

  describe "money helpers" do
    it "converts amount_cents to amount in dollars" do
      charge = Charge.create!(external_id: "charge_123", amount_cents: 5000, currency: "USD")
      expect(charge.amount).to eq(50.0)
    end

    it "formats amount correctly" do
      charge = Charge.create!(external_id: "charge_123", amount_cents: 5000, currency: "USD")
      expect(charge.amount_formatted).to eq("$50.00")
    end

    it "handles large amounts correctly" do
      charge = Charge.create!(external_id: "charge_123", amount_cents: 123456, currency: "USD")
      expect(charge.amount).to eq(1234.56)
      expect(charge.amount_formatted).to eq("$1234.56")
    end
  end
end
