# Computes unrealized gain per asset and total given a hash of symbol => current price.
# Only includes assets that have open lots; missing prices are excluded from total.
class PortfolioUnrealizedGainsService
  UnrealizedEntry = Struct.new(:asset, :amount, :cost_basis, :current_price, :unrealized_gain, keyword_init: true)

  def initialize(prices)
    @prices = prices.transform_keys(&:to_s).transform_values { |v| BigDecimal(v.to_s) }
  end

  def call
    by_asset = []
    Asset.joins(:tax_lots).merge(TaxLot.open).distinct.find_each do |asset|
      open_lots = asset.open_lots.to_a
      next if open_lots.empty?

      amount = open_lots.sum(&:amount)
      cost_basis = open_lots.sum(&:cost_basis)
      current_price = @prices[asset.symbol]
      next unless current_price

      unrealized_gain = open_lots.sum { |lot| lot.unrealized_gain(current_price) }
      by_asset << UnrealizedEntry.new(
        asset: asset.symbol,
        amount: amount,
        cost_basis: cost_basis,
        current_price: current_price,
        unrealized_gain: unrealized_gain
      )
    end

    total_unrealized_gain = by_asset.sum(&:unrealized_gain)

    {
      by_asset: by_asset.map { |e|
        { asset: e.asset, amount: e.amount, cost_basis: e.cost_basis,
          current_price: e.current_price, unrealized_gain: e.unrealized_gain }
      },
      total_unrealized_gain: total_unrealized_gain
    }
  end
end
