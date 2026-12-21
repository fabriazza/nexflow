FactoryBot.define do
  factory :consumption do
    user { meter.user }
    meter
    sequence(:value) { |n| 10 + n }
    recorded_at { Time.zone.local(2025, 1, 10, 12, 0, 0) }
    source { "manual" }
  end
end
