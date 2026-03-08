class Wallet < ApplicationRecord
  has_many :transactions, dependent: :destroy

  validates :name, presence: true

  SUPPORTED_EXCHANGES = %w[binance coinbase kraken gemini manual].freeze

  validates :exchange, inclusion: { in: SUPPORTED_EXCHANGES }, allow_nil: true

  def assets
    Asset.joins(:transactions).where(transactions: { wallet_id: id }).distinct
  end

  def total_value_usd
    transactions
      .where(type: "buy")
      .sum("amount * price")
  end
end
