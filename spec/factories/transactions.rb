FactoryBot.define do
  factory :transaction do
    wallet
    asset
    type { "buy" }
    amount { BigDecimal("1.0") }
    price { BigDecimal("30000.0") }
    fee { BigDecimal("0.0") }
    timestamp { 1.month.ago }
    exchange { "binance" }
  end

  trait :buy do
    type { "buy" }
  end

  trait :sell do
    type { "sell" }
  end

  trait :transfer do
    type { "transfer" }
  end
end
