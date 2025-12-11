class Evidence < ApplicationRecord
  # Associations
  belongs_to :dispute

  # Validations
  validates :kind, presence: true, inclusion: { in: %w[file note] }

  # Helper methods for metadata access
  def file_path
    metadata["file_path"]
  end

  def file_name
    metadata["file_name"]
  end

  def note
    metadata["note"]
  end

  def file_path=(path)
    metadata["file_path"] = path
  end

  def file_name=(name)
    metadata["file_name"] = name
  end

  def note=(text)
    metadata["note"] = text
  end

  # Check if evidence is a file
  def file?
    kind == "file"
  end

  # Check if evidence is a note
  def note?
    kind == "note"
  end

  # Display helper
  def display_name
    if file?
      file_name || file_path || "File"
    else
      note&.truncate(50) || "Note"
    end
  end
end
