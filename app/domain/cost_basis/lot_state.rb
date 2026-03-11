# In-memory representation of a single tax lot (open or closed).
# Used by CostBasisEngine to track state without persistence.
module CostBasis
  class LotState
    attr_reader :acquired_at, :source_transaction_id
    attr_accessor :amount, :cost_basis, :disposed_at, :gain

    def initialize(amount:, cost_basis:, acquired_at:, source_transaction_id:, disposed_at: nil, gain: nil)
      @amount = amount
      @cost_basis = cost_basis
      @acquired_at = acquired_at
      @source_transaction_id = source_transaction_id
      @disposed_at = disposed_at
      @gain = gain
    end

    def open?
      @disposed_at.nil?
    end

    def cost_per_unit
      return BigDecimal(0) if amount.zero?
      cost_basis / amount
    end
  end
end
