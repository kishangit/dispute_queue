class DisputeTransitionService
  def self.call(dispute:, to:, actor:, note: nil, details: {}, justification: nil, action: "status_change")
    new(dispute:, to:, actor:, note:, details:, justification:, action:).call
  end

  def initialize(dispute:, to:, actor:, note:, details:, justification:, action:)
    @dispute = dispute
    @to = to
    @actor = actor
    @note = note
    @details = details || {}
    @justification = justification
    @action = action
  end

  def call
    raise ArgumentError, "actor is required" unless @actor
    return @dispute if @dispute.status == @to

    from_status = @dispute.status
    @dispute.transition_to!(@to, justification: @justification)

    CaseAction.create!(
      dispute: @dispute,
      actor: @actor,
      action: @action,
      note: @note,
      details: @details.merge(from_status:, to_status: @to, justification: @justification).compact
    )

    @dispute
  end
end
