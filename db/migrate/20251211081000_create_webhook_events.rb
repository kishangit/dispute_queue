class CreateWebhookEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_events do |t|
      t.string :external_id, null: false
      t.string :dispute_external_id, null: false
      t.string :charge_external_id, null: false
      t.string :event_type, null: false
      t.datetime :occurred_at, null: false
      t.jsonb :payload, default: {}

      t.timestamps
    end

    add_index :webhook_events,
              %i[external_id event_type occurred_at],
              unique: true,
              name: "index_webhook_events_on_ext_and_event_type_and_occ_at"
  end
end
