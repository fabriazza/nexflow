FactoryBot.define do
  factory :ingestion_source do
    user
    name { "My source" }
    kind { "rest" }
    enabled { true }
    config { {} }
  end
end
