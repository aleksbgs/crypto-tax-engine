FactoryBot.define do
  factory :tax_lot do
    asset
    source_transaction { association :transaction, asset: asset }
    amount { BigDecimal("1.0") }
    cost_basis { BigDecimal("30000.0") }
    acquired_at { 2.years.ago }
  end

  trait :disposed do
    disposed_at { 1.month.ago }
    gain { BigDecimal("5000.0") }
  end
end
