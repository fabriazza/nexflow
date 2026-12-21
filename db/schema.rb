# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_22_090005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "consumptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.decimal "value", precision: 14, scale: 4
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "meter_id", null: false
    t.datetime "recorded_at", null: false
    t.string "source", default: "manual", null: false
    t.jsonb "raw_payload"
    t.index ["meter_id", "recorded_at"], name: "index_consumptions_on_meter_id_and_recorded_at", unique: true
    t.index ["meter_id"], name: "index_consumptions_on_meter_id"
    t.index ["recorded_at"], name: "index_consumptions_on_recorded_at"
    t.index ["user_id"], name: "index_consumptions_on_user_id"
  end

  create_table "ingestion_events", force: :cascade do |t|
    t.bigint "ingestion_source_id", null: false
    t.string "status", default: "ok", null: false
    t.integer "readings_count", default: 0, null: false
    t.integer "duplicates_count", default: 0, null: false
    t.text "error"
    t.jsonb "payload"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ingestion_source_id", "created_at"], name: "index_ingestion_events_on_ingestion_source_id_and_created_at"
    t.index ["ingestion_source_id"], name: "index_ingestion_events_on_ingestion_source_id"
  end

  create_table "ingestion_sources", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.string "token_digest"
    t.string "token_hint"
    t.jsonb "config", default: {}, null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "last_seen_at"
    t.text "last_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_ingestion_sources_on_token_digest", unique: true
    t.index ["user_id"], name: "index_ingestion_sources_on_user_id"
  end

  create_table "meters", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "utility_type_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.string "reading_mode", default: "cumulative", null: false
    t.string "unit", null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_recorded_at"
    t.decimal "last_value", precision: 14, scale: 4
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "slug"], name: "index_meters_on_user_id_and_slug", unique: true
    t.index ["user_id"], name: "index_meters_on_user_id"
    t.index ["utility_type_id"], name: "index_meters_on_utility_type_id"
  end

  create_table "tariffs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "utility_type_id", null: false
    t.string "name", null: false
    t.string "currency", default: "EUR", null: false
    t.decimal "price_per_unit", precision: 12, scale: 4, default: "0.0", null: false
    t.jsonb "tier_brackets", default: [], null: false
    t.decimal "fixed_charge_monthly", precision: 12, scale: 2, default: "0.0", null: false
    t.date "effective_from", null: false
    t.date "effective_to"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "utility_type_id", "effective_from"], name: "index_tariffs_on_user_utility_effective"
    t.index ["user_id"], name: "index_tariffs_on_user_id"
    t.index ["utility_type_id"], name: "index_tariffs_on_utility_type_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "full_name", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale", default: "en", null: false
    t.string "currency", default: "EUR", null: false
    t.string "monitor_token_digest"
    t.string "monitor_token_hint"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["monitor_token_digest"], name: "index_users_on_monitor_token_digest", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "utility_types", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "unit"
    t.string "slug"
    t.index ["slug"], name: "index_utility_types_on_slug", unique: true
  end

  add_foreign_key "consumptions", "meters"
  add_foreign_key "consumptions", "users"
  add_foreign_key "ingestion_events", "ingestion_sources"
  add_foreign_key "ingestion_sources", "users"
  add_foreign_key "meters", "users"
  add_foreign_key "meters", "utility_types"
  add_foreign_key "tariffs", "users"
  add_foreign_key "tariffs", "utility_types"
end
