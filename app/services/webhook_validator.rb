class WebhookValidator
  REQUIRED_KEYS = %w[
    charge_external_id
    dispute_external_id
    amount
    currency
    status
    event_type
    occurred_at
  ].freeze

  EVENT_TYPES = %w[dispute.opened dispute.updated dispute.closed].freeze
  STATUS_VALUES = %w[open needs_evidence awaiting_decision won lost].freeze
  CURRENCY_REGEX = /\A[A-Z]{3}\z/

  def initialize(payload)
    @payload = payload || {}
  end

  def validate
    errors = []

    missing = REQUIRED_KEYS.select { |key| blank?(@payload[key]) }
    errors << "Missing required fields: #{missing.join(', ')}" if missing.any?

    errors << "event_type must be one of: #{EVENT_TYPES.join(', ')}" if present?(@payload["event_type"]) && !EVENT_TYPES.include?(@payload["event_type"])
    errors << "status must be one of: #{STATUS_VALUES.join(', ')}" if present?(@payload["status"]) && !STATUS_VALUES.include?(@payload["status"])

    unless integer_like?(@payload["amount"])
      errors << "amount must be an integer (cents)"
    else
      errors << "amount must be greater than 0" if @payload["amount"].to_i <= 0
    end

    if present?(@payload["currency"]) && @payload["currency"] !~ CURRENCY_REGEX
      errors << "currency must be a 3-letter uppercase code"
    end

    if present?(@payload["occurred_at"]) && !time_like?(@payload["occurred_at"])
      errors << "occurred_at must be an ISO8601 timestamp"
    end

    errors
  end

  private

  def blank?(value)
    value.respond_to?(:empty?) ? value.empty? : !value
  end

  def present?(value)
    !blank?(value)
  end

  def integer_like?(value)
    Integer(value)
    true
  rescue ArgumentError, TypeError
    false
  end

  def time_like?(value)
    Time.parse(value.to_s)
    true
  rescue ArgumentError, TypeError
    false
  end
end
