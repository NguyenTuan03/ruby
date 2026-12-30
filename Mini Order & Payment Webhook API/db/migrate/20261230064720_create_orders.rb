class CreateOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :orders do |t|
      t.references :user, null: false, foreign_key: true
      t.string :order_code
      t.integer :amount
      t.string :currency
      t.integer :status
      t.string :idempotency_key
      t.string :request_digest

      t.timestamps
    end

    add_index :orders, :order_code, unique: true
    add_index :orders, [ :user_id, :idempotency_key ], unique: true
  end
end
