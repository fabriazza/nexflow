class CreateMeters < ActiveRecord::Migration[8.1]
  def change
    create_table :meters do |t|
      t.references :user, null: false, foreign_key: true
      t.references :utility_type, null: false, foreign_key: true
      t.string :name, null: false
      t.string :slug, null: false
      t.string :reading_mode, null: false, default: "cumulative"
      t.string :unit, null: false
      t.boolean :active, null: false, default: true
      t.datetime :last_recorded_at
      t.decimal :last_value, precision: 14, scale: 4

      t.timestamps
    end

    add_index :meters, [ :user_id, :slug ], unique: true
  end
end
