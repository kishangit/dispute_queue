#!/usr/bin/env ruby
# Script to post webhook events to the dispute queue application
#
# Usage:
#   ruby scripts/post_webhook.rb opened
#   ruby scripts/post_webhook.rb updated
#   ruby scripts/post_webhook.rb closed
#   ruby scripts/post_webhook.rb opened charge_123 dispute_456 5000 USD
#
# Examples:
#   # Post a dispute.opened event
#   ruby scripts/post_webhook.rb opened
#
#   # Post a dispute.updated event
#   ruby scripts/post_webhook.rb updated
#
#   # Post a dispute.closed event (won)
#   ruby scripts/post_webhook.rb closed won
#
#   # Post a dispute.closed event (lost)
#   ruby scripts/post_webhook.rb closed lost
#
#   # Post with custom values
#   ruby scripts/post_webhook.rb opened charge_999 dispute_888 10000 USD

require "net/http"
require "json"
require "uri"
require "time"

# Default configuration
DEFAULT_URL = ENV.fetch("WEBHOOK_URL", "http://localhost:3000/webhooks/disputes")
DEFAULT_CHARGE_ID = "charge_#{rand(1000..9999)}"
DEFAULT_DISPUTE_ID = "dispute_#{rand(1000..9999)}"
DEFAULT_AMOUNT = 5000 # $50.00 in cents
DEFAULT_CURRENCY = "USD"

# Sample payloads for each event type
def sample_payloads
  {
    "opened" => {
      charge_external_id: DEFAULT_CHARGE_ID,
      dispute_external_id: DEFAULT_DISPUTE_ID,
      amount: DEFAULT_AMOUNT,
      currency: DEFAULT_CURRENCY,
      status: "open",
      event_type: "dispute.opened",
      occurred_at: Time.now.iso8601
    },
    "updated" => {
      charge_external_id: DEFAULT_CHARGE_ID,
      dispute_external_id: DEFAULT_DISPUTE_ID,
      amount: DEFAULT_AMOUNT,
      currency: DEFAULT_CURRENCY,
      status: "needs_evidence",
      event_type: "dispute.updated",
      occurred_at: Time.now.iso8601
    },
    "closed_won" => {
      charge_external_id: DEFAULT_CHARGE_ID,
      dispute_external_id: DEFAULT_DISPUTE_ID,
      amount: DEFAULT_AMOUNT,
      currency: DEFAULT_CURRENCY,
      status: "won",
      event_type: "dispute.closed",
      occurred_at: Time.now.iso8601
    },
    "closed_lost" => {
      charge_external_id: DEFAULT_CHARGE_ID,
      dispute_external_id: DEFAULT_DISPUTE_ID,
      amount: DEFAULT_AMOUNT,
      currency: DEFAULT_CURRENCY,
      status: "lost",
      event_type: "dispute.closed",
      occurred_at: Time.now.iso8601
    }
  }
end

def build_payload(args)
  event_type = args[0]&.downcase
  status_arg = args[1]&.downcase

  case event_type
  when "opened"
    payload = sample_payloads["opened"].dup
  when "updated"
    payload = sample_payloads["updated"].dup
  when "closed"
    if status_arg == "won"
      payload = sample_payloads["closed_won"].dup
    elsif status_arg == "lost"
      payload = sample_payloads["closed_lost"].dup
    else
      # Default to won if no status specified
      payload = sample_payloads["closed_won"].dup
    end
  else
    puts "❌ Unknown event type: #{event_type}"
    puts "Valid types: opened, updated, closed"
    exit 1
  end

  # Override with custom values if provided
  payload[:charge_external_id] = args[2] if args[2]
  payload[:dispute_external_id] = args[3] if args[3]
  payload[:amount] = args[4].to_i if args[4]
  payload[:currency] = args[5] if args[5]

  payload
end

def post_webhook(url, payload)
  uri = URI(url)
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = (uri.scheme == "https")

  request = Net::HTTP::Post.new(uri.path)
  request["Content-Type"] = "application/json"
  request.body = payload.to_json

  response = http.request(request)

  {
    code: response.code.to_i,
    body: response.body,
    success: response.code.to_i == 202
  }
rescue => e
  {
    code: 0,
    body: e.message,
    success: false,
    error: e
  }
end

def print_usage
  puts <<~USAGE
    Usage: ruby scripts/post_webhook.rb <event_type> [status] [charge_id] [dispute_id] [amount] [currency]

    Event Types:
      opened  - Post a dispute.opened event
      updated - Post a dispute.updated event
      closed  - Post a dispute.closed event (requires status: won or lost)

    Examples:
      ruby scripts/post_webhook.rb opened
      ruby scripts/post_webhook.rb updated
      ruby scripts/post_webhook.rb closed won
      ruby scripts/post_webhook.rb closed lost
      ruby scripts/post_webhook.rb opened charge_123 dispute_456 10000 USD

    Environment Variables:
      WEBHOOK_URL - Webhook endpoint URL (default: http://localhost:3000/webhooks/disputes)
  USAGE
end

# Main execution
if ARGV.empty? || ARGV[0] == "--help" || ARGV[0] == "-h"
  print_usage
  exit 0
end

payload = build_payload(ARGV)
url = DEFAULT_URL

puts "📤 Posting webhook to: #{url}"
puts "📋 Payload:"
puts JSON.pretty_generate(payload)
puts

result = post_webhook(url, payload)

if result[:success]
  puts "✅ Webhook accepted (202 Accepted)"
  puts "   Event queued for processing"
else
  puts "❌ Webhook failed"
  puts "   Status: #{result[:code]}"
  puts "   Response: #{result[:body]}"
  if result[:error]
    puts "   Error: #{result[:error].message}"
  end
  exit 1
end
