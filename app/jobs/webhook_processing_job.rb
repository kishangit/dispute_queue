class WebhookProcessingJob
  include Sidekiq::Job

  def perform(payload)
    data = payload.deep_symbolize_keys
    occurred_at = parse_time!(data[:occurred_at])

    # Skip if this event was already processed
    return if webhook_event_exists?(data, occurred_at)

    ActiveRecord::Base.transaction do
      record_webhook_event!(data, occurred_at)

      charge = find_or_create_charge!(data)
      dispute = find_or_create_dispute!(data, charge, occurred_at)

      # Out-of-order protection: ignore events older than last processed
      last_processed_at = last_processed_timestamp(dispute)
      if last_processed_at && occurred_at < last_processed_at
        Rails.logger.info("Skipping out-of-order event for dispute #{dispute.external_id}")
        return
      end

      apply_dispute_update!(dispute, data, occurred_at)
      persist_last_processed!(dispute, occurred_at, data)
      create_case_action!(dispute, data)
    end
  rescue => e
    Rails.logger.error("WebhookProcessingJob failed: #{e.class} - #{e.message}")
    raise
  end

  private

  def parse_time!(value)
    Time.parse(value.to_s)
  rescue ArgumentError, TypeError
    raise ArgumentError, "Invalid occurred_at timestamp"
  end

  def webhook_event_exists?(data, occurred_at)
    WebhookEvent.exists?(
      external_id: data[:dispute_external_id],
      event_type: data[:event_type],
      occurred_at: occurred_at
    )
  end

  def record_webhook_event!(data, occurred_at)
    WebhookEvent.create!(
      external_id: data[:dispute_external_id],
      dispute_external_id: data[:dispute_external_id],
      charge_external_id: data[:charge_external_id],
      event_type: data[:event_type],
      occurred_at: occurred_at,
      payload: data
    )
  end

  def find_or_create_charge!(data)
    Charge.find_or_create_by!(external_id: data[:charge_external_id]) do |c|
      c.amount_cents = data[:amount].to_i
      c.currency = data[:currency]
    end
  end

  def find_or_create_dispute!(data, charge, occurred_at)
    dispute = Dispute.find_or_initialize_by(external_id: data[:dispute_external_id])
    is_new_record = dispute.new_record?

    dispute.charge ||= charge
    dispute.amount_cents ||= data[:amount].to_i
    dispute.currency ||= data[:currency]
    dispute.status ||= data[:status]

    # Setting opened_at when dispute is first created, or when dispute.opened event is received
    if is_new_record || data[:event_type] == "dispute.opened"
      dispute.opened_at ||= occurred_at
    end

    dispute.save! if dispute.changed?
    dispute
  end

  def last_processed_timestamp(dispute)
    ts = dispute.external_payload["last_occurred_at"]
    ts.present? ? Time.parse(ts.to_s) : nil
  rescue ArgumentError
    nil
  end

  def apply_dispute_update!(dispute, data, occurred_at)
    desired_status = data[:status]

    # Skip if status already set
    return if dispute.status == desired_status

    DisputeTransitionService.call(
      dispute: dispute,
      to: desired_status,
      actor: system_actor,
      note: data[:event_type],
      details: data,
      justification: nil,
      action: data[:event_type]
    )

    # Ensure closed_at is set for terminal states if the transition helper didn't set it
    if %w[won lost].include?(desired_status) && dispute.closed_at.nil?
      dispute.update!(closed_at: occurred_at)
    end
  end

  def persist_last_processed!(dispute, occurred_at, data)
    payload = (dispute.external_payload || {}).dup
    payload["last_occurred_at"] = occurred_at.iso8601
    payload["last_event_type"] = data[:event_type]
    payload["last_raw_event"] = data
    dispute.update!(external_payload: payload)
  end

  def create_case_action!(dispute, data)
    actor = system_actor
    CaseAction.create!(
      dispute: dispute,
      actor: actor,
      action: data[:event_type],
      note: data[:status],
      details: data
    )
  end

  def system_actor
    User.find_or_create_by!(email: "system@webhooks.local") do |u|
      u.password = SecureRandom.hex(12)
      u.role = :admin
      u.time_zone = "UTC"
    end
  end
end
