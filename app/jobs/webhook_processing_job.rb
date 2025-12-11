class WebhookProcessingJob
  include Sidekiq::Job

  def perform(payload)
    Rails.logger.info("WebhookProcessingJob received payload: #{payload.inspect}")
  end
end
