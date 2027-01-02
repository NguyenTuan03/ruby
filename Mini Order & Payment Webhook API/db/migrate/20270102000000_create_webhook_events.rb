class CreateWebhookEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_events do |t|
      t.string :event_id, null: false

      t.timestamps
    end
    add_index :webhook_events, :event_id, unique: true
  end
end
