class Transaction < ApplicationRecord
  self.inheritance_column = nil  # disable STI — type is our domain field

  belongs_to :wallet
  belongs_to :asset
  has_many :tax_lots

  TYPES = %w[buy sell transfer].freeze

  validates :type, inclusion: { in: TYPES }
  validates :amount, :price, numericality: { greater_than: 0 }
  validates :fee, numericality: { greater_than_or_equal_to: 0 }
  validates :timestamp, presence: true
  validates :tx_hash, uniqueness: { scope: :exchange }, allow_nil: true

  scope :buys,      -> { where(type: "buy") }
  scope :sells,     -> { where(type: "sell") }
  scope :transfers, -> { where(type: "transfer") }
  scope :ordered,   -> { order(:timestamp) }

  def total_cost
    (amount * price) + fee
  end

  def proceeds
    amount * price
  end
end
