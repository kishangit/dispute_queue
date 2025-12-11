namespace :sample_data do
  desc "Generate sample charges and disputes for testing"
  task generate: :environment do
    puts "Creating sample data..."

    # Create or get system user for webhook actions
    system_user = User.find_or_create_by!(email: "system@webhooks.local") do |u|
      u.password = SecureRandom.hex(16)
      u.role = :admin
      u.time_zone = "UTC"
    end

    # Generate unique timestamp suffix for this run
    timestamp_suffix = Time.now.to_i

    # Create sample charges
    charges = []
    10.times do |i|
      charge = Charge.create!(
        external_id: "charge_#{timestamp_suffix}_#{i + 1}",
        amount_cents: rand(1000..50000), # $10 to $500
        currency: "USD"
      )
      charges << charge
      puts "Created charge: #{charge.external_id} - #{charge.amount_formatted}"
    end

    # Create sample disputes in various states
    statuses = ["open", "needs_evidence", "awaiting_decision", "won", "lost"]

    charges.each_with_index do |charge, i|
      status = statuses[i % statuses.length]

      dispute = Dispute.create!(
        external_id: "dispute_#{timestamp_suffix}_#{i + 1}",
        charge: charge,
        status: status,
        amount_cents: charge.amount_cents,
        currency: "USD",
        opened_at: rand(30.days).seconds.ago,
        closed_at: status.in?(["won", "lost"]) ? rand(1..14).days.ago : nil
      )

      # Add some evidence
      if status != "open"
        Evidence.create!(
          dispute: dispute,
          kind: "note",
          metadata: { "note" => "Sample evidence note for dispute #{dispute.external_id}" }
        )
      end

      # Add case actions for state transitions
      if status == "needs_evidence"
        CaseAction.create!(
          dispute: dispute,
          actor: system_user,
          action: "status_change",
          note: "Dispute opened",
          details: { from_status: nil, to_status: "open" }
        )
        CaseAction.create!(
          dispute: dispute,
          actor: system_user,
          action: "status_change",
          note: "Requesting evidence",
          details: { from_status: "open", to_status: "needs_evidence" }
        )
      elsif status == "awaiting_decision"
        CaseAction.create!(
          dispute: dispute,
          actor: system_user,
          action: "status_change",
          note: "Evidence provided, awaiting decision",
          details: { from_status: "needs_evidence", to_status: "awaiting_decision" }
        )
      elsif status.in?(["won", "lost"])
        CaseAction.create!(
          dispute: dispute,
          actor: system_user,
          action: "status_change",
          note: "Dispute #{status}",
          details: { from_status: "awaiting_decision", to_status: status }
        )
      end

      puts "Created dispute: #{dispute.external_id} - Status: #{dispute.status} - Amount: #{dispute.amount_formatted}"
    end

    puts "\n✅ Sample data created successfully!"
    puts "Total Charges: #{Charge.count}"
    puts "Total Disputes: #{Dispute.count}"
    puts "Total Evidence: #{Evidence.count}"
    puts "Total Case Actions: #{CaseAction.count}"
  end

  desc "Clear all sample data (charges, disputes, evidence, case actions)"
  task clear: :environment do
    puts "Clearing sample data..."
    CaseAction.delete_all
    Evidence.delete_all
    Dispute.delete_all
    Charge.delete_all
    puts "✅ Sample data cleared!"
  end
end
