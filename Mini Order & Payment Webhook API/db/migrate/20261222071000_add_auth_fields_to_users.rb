class AddAuthFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :email_address, :string, null: false
    add_column :users, :password_digest, :string, null: false
    add_column :users, :name, :string
    add_column :users, :role, :integer, null: false, default: 0

    add_index :users, :email_address, unique: true
  end
end
