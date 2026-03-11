class TaxLot < ApplicationRecord
  belongs_to :asset
  belongs_to :source_transaction, class_name: "Transaction", foreign_key: :transaction_id

  validates :amount, :cost_basis, :acquired_at, presence: true
  validates :amount, numericality: { greater_than: 0 }
  validates :cost_basis, numericality: { greater_than_or_equal_to: 0 }

  scope :open,      -> { current.where(disposed_at: nil) }
  scope :closed,    -> { current.where.not(disposed_at: nil) }
  scope :current,   -> { where(superseded_at: nil) }
  scope :superseded, -> { where.not(superseded_at: nil) }
  scope :fifo,      -> { order(:acquired_at) }
  scope :lifo,      -> { order(acquired_at: :desc) }
  scope :hifo,      -> { order(cost_basis: :desc) }

  def long_term?
    return false if disposed_at.nil?
    (disposed_at.to_date - acquired_at.to_date).to_i > 365
  end

  def short_term?
    !long_term?
  end

  def cost_per_unit
    cost_basis / amount
  end

  def unrealized_gain(current_price)
    (current_price - cost_per_unit) * amount
  end
end
