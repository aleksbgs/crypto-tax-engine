class CostBasisCalculator
  METHODS = %w[fifo lifo hifo].freeze

  def initialize(transactions, method: :fifo)
    @transactions = transactions.sort_by(&:timestamp)
    @method = method.to_s.downcase
    raise ArgumentError, "Unknown method: #{@method}" unless METHODS.include?(@method)
  end

  def calculate
    return [] if @transactions.empty?

    asset = @transactions.first.asset
    events = @transactions.map { |tx| to_event(tx) }
    lot_states = CostBasis::Engine.new(events, method: @method, logger: Rails.logger).run

    if lot_states.any?
      CostBasis::Persistence.new(asset).persist(lot_states)
    end

    TaxLot.current.where(asset: asset).to_a
  end

  private

  def to_event(tx)
    CostBasis::TransactionEvent.new(
      id: tx.id,
      type: tx.type,
      amount: tx.amount,
      total_cost: tx.total_cost,
      proceeds: tx.proceeds,
      timestamp: tx.timestamp,
      asset_id: tx.asset_id
    )
  end
end
