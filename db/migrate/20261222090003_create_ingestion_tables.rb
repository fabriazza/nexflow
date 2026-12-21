class CreateIngestionTables < ActiveRecord::Migration[8.1]
  def change
    create_table :ingestion_sources do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :kind, null: false
      t.string :token_digest
      t.string :token_hint
      t.jsonb :config, null: false, default: {}
      t.boolean :enabled, null: false, default: true
      t.datetime :last_seen_at
      t.text :last_error

      t.timestamps
    end

    add_index :ingestion_sources, :token_digest, unique: true

    create_table :ingestion_events do |t|
      t.references :ingestion_source, null: false, foreign_key: true
      t.string :status, null: false, default: "ok"
      t.integer :readings_count, null: false, default: 0
      t.integer :duplicates_count, null: false, default: 0
      t.text :error
      t.jsonb :payload

      t.timestamps
    end

    add_index :ingestion_events, [ :ingestion_source_id, :created_at ]
  end
end
