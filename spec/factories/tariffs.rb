FactoryBot.define do
  factory :tariff do
    user
    utility_type
    name { "Standard" }
    currency { "EUR" }
    price_per_unit { 0.25 }
    fixed_charge_monthly { 5 }
    effective_from { Date.new(2024, 1, 1) }
  end
end
