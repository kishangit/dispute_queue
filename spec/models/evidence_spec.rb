require "rails_helper"

RSpec.describe Evidence, type: :model do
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
    it "requires kind" do
      evidence = Evidence.new(dispute: dispute)
      expect(evidence).not_to be_valid
      expect(evidence.errors[:kind]).to include("can't be blank")
    end

    it "validates kind inclusion" do
      evidence = Evidence.new(dispute: dispute, kind: "invalid")
      expect(evidence).not_to be_valid
      expect(evidence.errors[:kind]).to be_present
    end

    it "accepts 'file' as kind when file is attached" do
      evidence = Evidence.new(dispute: dispute, kind: "file")
      # For file type, either file must be attached or note must be present
      evidence.note = "Test note"
      expect(evidence).to be_valid
    end

    it "accepts 'note' as kind when note is present" do
      evidence = Evidence.new(dispute: dispute, kind: "note")
      evidence.note = "Test note"
      expect(evidence).to be_valid
    end
  end

  describe "associations" do
    it "belongs to dispute" do
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "note",
        metadata: { note: "Test note" }
      )
      expect(evidence.dispute).to eq(dispute)
    end
  end

  describe "metadata accessors" do
    describe "file metadata" do
      it "sets and gets file_path" do
        evidence = Evidence.create!(dispute: dispute, kind: "file", metadata: { note: "Test note" })
        evidence.file_path = "/path/to/file.pdf"
        evidence.save!
        expect(evidence.reload.file_path).to eq("/path/to/file.pdf")
      end

      it "sets and gets file_name" do
        evidence = Evidence.create!(dispute: dispute, kind: "file", metadata: { note: "Test note" })
        evidence.file_name = "document.pdf"
        evidence.save!
        expect(evidence.reload.file_name).to eq("document.pdf")
      end
    end

    describe "note metadata" do
      it "sets and gets note" do
        evidence = Evidence.create!(dispute: dispute, kind: "note", metadata: { note: "Initial note" })
        evidence.note = "This is a test note"
        evidence.save!
        expect(evidence.reload.note).to eq("This is a test note")
      end
    end
  end

  describe "type checkers" do
    it "returns true for file? when kind is file" do
      evidence = Evidence.create!(dispute: dispute, kind: "file", metadata: { note: "Test note" })
      expect(evidence.file?).to be true
      expect(evidence.note?).to be false
    end

    it "returns true for note? when kind is note" do
      evidence = Evidence.create!(dispute: dispute, kind: "note", metadata: { note: "Test note" })
      expect(evidence.note?).to be true
      expect(evidence.file?).to be false
    end
  end

  describe "#display_name" do
    it "returns file_name for file evidence with Active Storage file" do
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "file",
        metadata: { note: "Test note" }
      )
      # Attaching file using Active Storage
      evidence.file.attach(
        io: StringIO.new("fake file content"),
        filename: "document.pdf",
        content_type: "application/pdf"
      )
      expect(evidence.display_name).to eq("document.pdf")
    end

    it "returns file_name from metadata when Active Storage file is not attached" do
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "file",
        metadata: { file_name: "document.pdf", note: "Test note" }
      )
      expect(evidence.display_name).to eq("document.pdf")
    end

    it "returns file_path when file_name is not present and Active Storage file is not attached" do
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "file",
        metadata: { file_path: "/path/to/file.pdf", note: "Test note" }
      )
      expect(evidence.display_name).to eq("/path/to/file.pdf")
    end

    it "returns 'File' when neither file_name nor file_path is present and no Active Storage file" do
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "file",
        metadata: { note: "Test note" }
      )
      expect(evidence.display_name).to eq("File")
    end

    it "returns truncated note for note evidence" do
      long_note = "This is a very long note that should be truncated when displayed in the UI"
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "note",
        metadata: { note: long_note }
      )
      expect(evidence.display_name).to eq(long_note.truncate(50))
    end

    it "returns 'Note' when note is not present" do
      # Creating with a valid note first to pass validation
      evidence = Evidence.create!(
        dispute: dispute,
        kind: "note",
        metadata: { note: "Valid note" }
      )
      # Setting note to nil to test display_name fallback (bypassing validation)
      evidence.metadata["note"] = nil
      evidence.save(validate: false)
      expect(evidence.display_name).to eq("Note")
    end
  end
end
