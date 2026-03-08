class Asset < ApplicationRecord
  has_many :transactions
  has_many :tax_lots

  validates :symbol, presence: true, uniqueness: { case_sensitive: false }

  before_save { self.symbol = symbol.upcase }

  def open_lots
    tax_lots.where(disposed_at: nil).order(:acquired_at)
  end

  def total_gain
    tax_lots.where.not(gain: nil).sum(:gain)
  end

  def short_term_gain
    tax_lots
      .where.not(gain: nil)
      .where("disposed_at - acquired_at <= interval '1 year'")
      .sum(:gain)
  end

  def long_term_gain
    tax_lots
      .where.not(gain: nil)
      .where("disposed_at - acquired_at > interval '1 year'")
      .sum(:gain)
  end
end
