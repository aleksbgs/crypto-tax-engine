# Value object for a single transaction event in cost-basis calculation.
# Used by CostBasisEngine (pure logic) without touching ActiveRecord.
module CostBasis
  class TransactionEvent
    attr_reader :id, :type, :amount, :total_cost, :proceeds, :timestamp, :asset_id

    def initialize(id:, type:, amount:, total_cost:, proceeds:, timestamp:, asset_id:)
      @id = id
      @type = type.to_s
      @amount = amount
      @total_cost = total_cost
      @proceeds = proceeds
      @timestamp = timestamp
      @asset_id = asset_id
    end

    def buy?
      @type == "buy"
    end

    def sell?
      @type == "sell"
    end
  end
end
