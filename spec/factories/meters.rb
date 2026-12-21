FactoryBot.define do
  factory :meter do
    user
    utility_type
    sequence(:name) { |n| "Meter #{n}" }
    sequence(:slug) { |n| "meter-#{n}" }
    reading_mode { "interval" }
    unit { "kWh" }
    active { true }
  end
end
