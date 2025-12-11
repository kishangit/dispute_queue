module Webhooks
  class DisputesController < ActionController::API
    # Webhooks are called by external systems; skip CSRF protection.
    protect_from_forgery with: :null_session if respond_to?(:protect_from_forgery)

    # POST /webhooks/disputes
    def create
      permitted = webhook_params

      missing = required_keys.select { |key| permitted[key].blank? }
      return render json: { error: "Missing required fields: #{missing.join(', ')}" }, status: :bad_request if missing.any?

      unless integer_like?(permitted[:amount])
        return render json: { error: "amount must be an integer (cents)" }, status: :bad_request
      end

      WebhookProcessingJob.perform_async(permitted.to_h)
      head :accepted
    rescue JSON::ParserError
      render json: { error: "Invalid JSON body" }, status: :bad_request
    end

    private

    def webhook_params
      params.permit(
        :charge_external_id,
        :dispute_external_id,
        :amount,
        :currency,
        :status,
        :event_type,
        :occurred_at,
        payload: {}
      )
    end

    def required_keys
      %w[charge_external_id dispute_external_id amount currency status event_type occurred_at]
    end

    def integer_like?(value)
      Integer(value)
      true
    rescue ArgumentError, TypeError
      false
    end
  end
end
