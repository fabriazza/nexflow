FactoryBot.define do
  factory :utility_type do
    sequence(:name) { |n| "Utility #{n}" }
    sequence(:slug) { |n| "utility-#{n}" }
    unit { "kWh" }
  end
end
