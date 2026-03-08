FactoryBot.define do
  factory :asset do
    sequence(:symbol) { |n| "COIN#{n}" }
    name { "Coin #{symbol}" }

    trait :btc do
      symbol { "BTC" }
      name   { "Bitcoin" }
    end

    trait :eth do
      symbol { "ETH" }
      name   { "Ethereum" }
    end
  end
end
