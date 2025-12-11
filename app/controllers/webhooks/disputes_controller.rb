module Webhooks
  class DisputesController < ActionController::API
    # Webhooks are called by external systems, so skip CSRF protection.
    protect_from_forgery with: :null_session if respond_to?(:protect_from_forgery)

    # POST /webhooks/disputes
    def create
      # Convert to native JSON-compatible hash for Sidekiq (requires native JSON types)
      payload = webhook_params.to_h.as_json
      errors = WebhookValidator.new(payload).validate
      return render json: { errors: errors }, status: :bad_request if errors.any?

      WebhookProcessingJob.perform_async(payload)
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
  end
end
