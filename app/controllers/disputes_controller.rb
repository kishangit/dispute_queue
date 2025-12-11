class DisputesController < ApplicationController
  # Everyone signed in (including read_only) can see list & show
  before_action :set_dispute, only: [:show, :update, :transition, :attach_evidence, :remove_evidence]

  # Only reviewers + admins can change state and manage evidence
  before_action :require_reviewer_or_admin!, only: [:update, :transition, :attach_evidence, :remove_evidence]

  def index
    @disputes = Dispute.all
    @disputes = @disputes.by_status(params[:status]) if params[:status].present?
    @disputes = apply_date_range_filter(@disputes) if params[:from].present? && params[:to].present?
    @disputes = @disputes.recent
  end

  def show
    @case_actions = @dispute.case_actions.recent
    @evidence = @dispute.evidence.order(created_at: :desc)
    @possible_transitions = DisputeStateMachine::STATES.select { |s| @dispute.can_transition_to?(s) }
    @current_status = @dispute.status
    @requires_justification = @possible_transitions.include?("open") && 
                              DisputeStateMachine.requires_justification?(from: @current_status, to: "open")
  end

  def update
    new_status = params[:status]
    transition_dispute(new_status, "Dispute status updated to #{new_status}")
  end

  def transition
    new_status = params[:to] || params[:status]
    transition_dispute(new_status, "Dispute transitioned to #{new_status}")
  end

  def attach_evidence
    kind = params[:kind] || "note"
    note_text = params[:note]
    file_note_text = params[:file_note]
    uploaded_file = params[:file]

    evidence = @dispute.evidence.build(kind: kind)

    # For note type, used note field
    # For file type, used file_note if provided, otherwise use note as fallback
    if kind == "note"
      evidence.note = note_text if note_text.present?
    else
      evidence.note = file_note_text if file_note_text.present?
      evidence.file.attach(uploaded_file) if uploaded_file.present?
    end

    if evidence.save
      create_evidence_audit_log("evidence_added", evidence.id, kind, "Added #{kind} evidence")
      redirect_to @dispute, notice: "Evidence added successfully"
    else
      redirect_to @dispute, alert: "Failed to add evidence: #{evidence.errors.full_messages.join(', ')}"
    end
  end

  def remove_evidence
    evidence = @dispute.evidence.find(params[:evidence_id])
    evidence_id = evidence.id
    evidence_kind = evidence.kind

    if evidence.destroy
      create_evidence_audit_log("evidence_removed", evidence_id, evidence_kind, "Removed #{evidence_kind} evidence")
      redirect_to @dispute, notice: "Evidence removed successfully"
    else
      redirect_to @dispute, alert: "Failed to remove evidence"
    end
  end

  private

  def set_dispute
    @dispute = Dispute.find(params[:id])
  end

  def apply_date_range_filter(disputes)
    from_date = Date.parse(params[:from]) rescue nil
    to_date = Date.parse(params[:to]) rescue nil
    return disputes unless from_date && to_date

    disputes.opened_between(from_date.beginning_of_day, to_date.end_of_day)
  end

  def transition_dispute(new_status, success_message)
    unless new_status.present?
      return redirect_to @dispute, alert: "Status is required"
    end

    begin
      DisputeTransitionService.call(
        dispute: @dispute,
        to: new_status,
        actor: current_user,
        note: params[:note],
        justification: params[:justification]
      )
      redirect_to @dispute, notice: success_message
    rescue ArgumentError => e
      redirect_to @dispute, alert: e.message
    end
  end

  def create_evidence_audit_log(action, evidence_id, kind, note)
    CaseAction.create!(
      dispute: @dispute,
      actor: current_user,
      action: action,
      note: note,
      details: { evidence_id: evidence_id, kind: kind }
    )
  end
end
