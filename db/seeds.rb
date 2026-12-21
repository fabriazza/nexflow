utility_catalog = [
  { slug: "electricity", name: "Electricity", unit: "kWh", legacy: [ "Elettricità", "Electricity" ] },
  { slug: "gas", name: "Gas", unit: "m³", legacy: [ "Gas" ] },
  { slug: "water", name: "Water", unit: "m³", legacy: [ "Acqua", "Water" ] }
]

utility_catalog.each do |attrs|
  utility = UtilityType.find_by(slug: attrs[:slug]) ||
            UtilityType.where(name: attrs[:legacy]).where(slug: nil).first ||
            UtilityType.new
  utility.assign_attributes(slug: attrs[:slug], name: attrs[:name], unit: attrs[:unit])
  utility.save!
end

if Rails.env.development? || ENV["NEXFLOW_DEMO"] == "1"
  user = User.find_or_initialize_by(email: "demo@example.com")
  if user.new_record?
    user.assign_attributes(
      full_name: "Demo User",
      password: "password123",
      password_confirmation: "password123",
      locale: "en",
      currency: "EUR"
    )
    user.save!
  end

  utilities = UtilityType.where(slug: %w[electricity gas water]).index_by(&:slug)

  meters = {
    "electricity" => { name: "Electricity", unit: "kWh", base: 9.5, amplitude: 3.5, season: 0.25, price: 0.25, fixed: 8.5 },
    "gas" => { name: "Gas", unit: "m³", base: 2.4, amplitude: 8.0, season: -0.9, price: 1.15, fixed: 5.0 },
    "water" => { name: "Water", unit: "m³", base: 0.35, amplitude: 0.1, season: -0.2, price: 2.10, fixed: 3.0 }
  }

  rng = Random.new(42)
  start_date = Date.current - 500.days

  meters.each do |slug, cfg|
    meter = user.meters.find_or_initialize_by(slug: slug)
    if meter.new_record?
      meter.assign_attributes(
        name: cfg[:name],
        utility_type: utilities.fetch(slug),
        unit: cfg[:unit],
        reading_mode: "interval",
        active: true
      )
      meter.save!
    end

    if user.tariffs.where(utility_type: utilities.fetch(slug)).none?
      user.tariffs.create!(
        utility_type: utilities.fetch(slug),
        name: "#{cfg[:name]} standard",
        currency: "EUR",
        price_per_unit: cfg[:price],
        fixed_charge_monthly: cfg[:fixed],
        effective_from: start_date
      )
    end

    next unless meter.consumptions.none?

    rows = []
    (start_date..Date.current).each do |date|
      day_of_year = date.yday.to_f / 365.0
      seasonal = Math.cos((day_of_year - 0.03) * 2 * Math::PI) * cfg[:amplitude] * cfg[:season]
      value = [ cfg[:base] + seasonal + rng.rand(-cfg[:base] * 0.15..cfg[:base] * 0.15), 0.01 ].max.round(3)
      rows << {
        user_id: user.id,
        meter_id: meter.id,
        value: value,
        recorded_at: Time.zone.local(date.year, date.month, date.day, 12, 0, 0),
        source: "csv",
        created_at: Time.current,
        updated_at: Time.current
      }
    end

    rows.each_slice(1000) { |slice| Consumption.insert_all!(slice) }
    last = Consumption.where(meter_id: meter.id).order(recorded_at: :desc).first
    meter.update_columns(last_recorded_at: last.recorded_at, last_value: last.value)
  end
end
