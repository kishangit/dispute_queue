class DisputeStateMachine
  STATES = %w[open needs_evidence awaiting_decision won lost].freeze

  TRANSITIONS = {
    "open" => %w[needs_evidence],
    "needs_evidence" => %w[awaiting_decision open],
    "awaiting_decision" => %w[won lost],
    "won" => %w[open],
    "lost" => %w[open]
  }.freeze

  def self.valid_state?(state)
    STATES.include?(state)
  end

  def self.allowed?(from:, to:)
    return false unless valid_state?(from) && valid_state?(to)
    return false if from == to
    TRANSITIONS.fetch(from, []).include?(to)
  end

  def self.requires_justification?(from:, to:)
    %w[won lost].include?(from) && to == "open"
  end
end
