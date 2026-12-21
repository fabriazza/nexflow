class AddAccountFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :locale, :string, default: "en", null: false
    add_column :users, :currency, :string, default: "EUR", null: false
    add_column :users, :monitor_token_digest, :string
    add_column :users, :monitor_token_hint, :string
    add_index :users, :monitor_token_digest, unique: true

    add_column :utility_types, :slug, :string
    add_index :utility_types, :slug, unique: true
  end
end
