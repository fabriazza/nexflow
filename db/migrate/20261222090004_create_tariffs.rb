class CreateTariffs < ActiveRecord::Migration[8.1]
  def change
    create_table :tariffs do |t|
      t.references :user, null: false, foreign_key: true
      t.references :utility_type, null: false, foreign_key: true
      t.string :name, null: false
      t.string :currency, null: false, default: "EUR"
      t.decimal :price_per_unit, precision: 12, scale: 4, null: false, default: 0
      t.jsonb :tier_brackets, null: false, default: []
      t.decimal :fixed_charge_monthly, precision: 12, scale: 2, null: false, default: 0
      t.date :effective_from, null: false
      t.date :effective_to

      t.timestamps
    end

    add_index :tariffs, [ :user_id, :utility_type_id, :effective_from ], name: "index_tariffs_on_user_utility_effective"
  end
end
