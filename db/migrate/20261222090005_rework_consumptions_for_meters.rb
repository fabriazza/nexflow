class ReworkConsumptionsForMeters < ActiveRecord::Migration[8.1]
  class MigrationUser < ActiveRecord::Base
    self.table_name = "users"
  end

  class MigrationUtilityType < ActiveRecord::Base
    self.table_name = "utility_types"
  end

  class MigrationMeter < ActiveRecord::Base
    self.table_name = "meters"
  end

  class MigrationConsumption < ActiveRecord::Base
    self.table_name = "consumptions"
  end

  def up
    add_column :consumptions, :meter_id, :bigint
    add_column :consumptions, :recorded_at, :datetime
    add_column :consumptions, :source, :string, null: false, default: "manual"
    add_column :consumptions, :raw_payload, :jsonb
    change_column :consumptions, :value, :decimal, precision: 14, scale: 4

    add_index :consumptions, :meter_id

    backfill_meters_and_timestamps

    change_column_null :consumptions, :meter_id, false
    change_column_null :consumptions, :recorded_at, false

    remove_index :consumptions, :reading_date, name: "index_consumptions_on_reading_date"
    remove_reference :consumptions, :utility_type, foreign_key: true

    add_index :consumptions, :recorded_at
    add_index :consumptions, [ :meter_id, :recorded_at ], unique: true
    add_foreign_key :consumptions, :meters

    remove_column :consumptions, :reading_date
  end

  def down
    add_reference :consumptions, :utility_type, foreign_key: true
    add_column :consumptions, :reading_date, :date
    change_column :consumptions, :value, :decimal, precision: 10, scale: 2

    execute <<~SQL
      UPDATE consumptions
      SET utility_type_id = meters.utility_type_id,
          reading_date = consumptions.recorded_at::date
      FROM meters
      WHERE meters.id = consumptions.meter_id
    SQL

    change_column_null :consumptions, :utility_type_id, false
    remove_index :consumptions, column: [ :meter_id, :recorded_at ]
    remove_index :consumptions, :recorded_at
    remove_foreign_key :consumptions, :meters
    remove_column :consumptions, :meter_id
    remove_column :consumptions, :recorded_at
    remove_column :consumptions, :source
    remove_column :consumptions, :raw_payload
    add_index :consumptions, :reading_date, name: "index_consumptions_on_reading_date"
  end

  private

  def backfill_meters_and_timestamps
    now = Time.current
    meters_by_key = {}
    used_timestamps = Hash.new { |h, k| h[k] = {} }

    MigrationConsumption.reset_column_information
    MigrationConsumption.order(:id).find_each do |consumption|
      next if consumption.reading_date.blank?

      key = [ consumption.user_id, consumption.utility_type_id ]
      meter = meters_by_key[key] ||= find_or_create_meter(consumption, now)

      recorded_at = Time.utc(consumption.reading_date.year, consumption.reading_date.month, consumption.reading_date.day)
      # Keep legacy rows that share a date: offset duplicates by one second.
      while used_timestamps[meter.id][recorded_at]
        recorded_at += 1.second
      end
      used_timestamps[meter.id][recorded_at] = true

      consumption.update_columns(meter_id: meter.id, recorded_at: recorded_at, source: "manual", raw_payload: nil)
    end
  end

  def find_or_create_meter(consumption, now)
    utility = MigrationUtilityType.find_by(id: consumption.utility_type_id)
    base_slug = utility&.slug.presence || utility&.name.to_s.parameterize.presence || "utility-#{consumption.utility_type_id}"
    slug = base_slug
    suffix = 1
    while MigrationMeter.exists?(user_id: consumption.user_id, slug: slug)
      suffix += 1
      slug = "#{base_slug}-#{suffix}"
    end

    MigrationMeter.create!(
      user_id: consumption.user_id,
      utility_type_id: consumption.utility_type_id,
      name: utility&.name.presence || base_slug.titleize,
      slug: slug,
      reading_mode: "cumulative",
      unit: utility&.unit.presence || "unit",
      active: true,
      created_at: now,
      updated_at: now
    )
  end
end
