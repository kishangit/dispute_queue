class Evidence < ApplicationRecord
  # Associations
  belongs_to :dispute
  has_one_attached :file

  # Validations
  validates :kind, presence: true, inclusion: { in: %w[file note] }
  validates :file, content_type: { in: ['image/jpeg', 'image/png', 'application/pdf'], message: 'must be a JPG, PNG, or PDF' },
                   size: { less_than: 10.megabytes, message: 'must be less than 10MB' },
                   if: -> { kind == 'file' && file.attached? }
  validate :file_or_note_present, if: -> { kind == 'file' }
  validate :note_present, if: -> { kind == 'note' }

  # Helper methods for metadata access
  def note
    metadata["note"]
  end

  def note=(text)
    metadata["note"] = text
  end

  # file_path and file_name accessors
  def file_path
    metadata["file_path"]
  end

  def file_path=(path)
    metadata["file_path"] = path
  end

  def file_name
    if file.attached?
      file.filename.to_s
    else
      metadata["file_name"]
    end
  end

  def file_name=(name)
    metadata["file_name"] = name
  end

  def file?
    kind == "file"
  end

  def note?
    kind == "note"
  end

  # Display helper
  def display_name
    if file?
      if file.attached?
        file.filename.to_s
      else
        metadata["file_name"] || metadata["file_path"] || "File"
      end
    else
      note&.truncate(50) || "Note"
    end
  end


  private

  def file_or_note_present
    unless file.attached? || note.present?
      errors.add(:base, "File must be attached or note must be provided")
    end
  end

  def note_present
    errors.add(:note, "is required") unless note.present?
  end
end
