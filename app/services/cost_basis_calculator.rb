class CostBasisCalculator
  METHODS = %w[fifo lifo hifo].freeze

  def initialize(transactions, method: :fifo)
    @transactions = transactions.sort_by(&:timestamp)
    @lots = []
    @method = method.to_s.downcase
    raise ArgumentError, "Unknown method: #{@method}" unless METHODS.include?(@method)
  end

  def calculate
    @transactions.each do |tx|
      case tx.type
      when "buy"
        open_lot(tx)
      when "sell"
        close_lots(tx)
      end
    end

    @lots
  end

  private

  def open_lot(tx)
    @lots << TaxLot.create!(
      asset: tx.asset,
      source_transaction: tx,
      amount: tx.amount,
      cost_basis: tx.total_cost,
      acquired_at: tx.timestamp
    )
  end

  def close_lots(tx)
    remaining = tx.amount
    proceeds_per_unit = tx.proceeds / tx.amount

    ordered_lots(tx.asset).each do |lot|
      break if remaining <= 0

      disposed_amount = [lot.amount, remaining].min
      proportion = disposed_amount / lot.amount
      realized_cost = lot.cost_basis * proportion
      proceeds = proceeds_per_unit * disposed_amount
      gain = proceeds - realized_cost

      if disposed_amount < lot.amount
        # Partial disposal — split the lot
        remaining_amount = lot.amount - disposed_amount
        remaining_cost = lot.cost_basis - realized_cost

        lot.update!(
          amount: remaining_amount,
          cost_basis: remaining_cost
        )

        TaxLot.create!(
          asset: lot.asset,
          source_transaction: tx,
          amount: disposed_amount,
          cost_basis: realized_cost,
          acquired_at: lot.acquired_at,
          disposed_at: tx.timestamp,
          gain: gain
        )
      else
        lot.update!(
          disposed_at: tx.timestamp,
          gain: gain
        )
      end

      remaining -= disposed_amount
    end

    if remaining > 0
      Rails.logger.warn "Oversold #{tx.asset.symbol} by #{remaining} units in tx #{tx.id}"
    end
  end

  def ordered_lots(asset)
    open_lots = TaxLot.open.where(asset: asset)

    case @method
    when "fifo" then open_lots.fifo
    when "lifo" then open_lots.lifo
    when "hifo" then open_lots.hifo
    end
  end
end
