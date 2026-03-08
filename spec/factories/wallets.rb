FactoryBot.define do
  factory :wallet do
    name { Faker::Company.name }
    exchange { "binance" }
    currency { "USD" }
  end
end
