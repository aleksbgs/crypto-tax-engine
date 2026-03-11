# Returns open positions (unrealized) across all assets: amount and cost basis per asset.
class PortfolioOpenPositionsService
  OpenPosition = Struct.new(:asset, :amount, :cost_basis, keyword_init: true)

  def call
    asset_ids_with_open_lots = TaxLot.open.distinct.pluck(:asset_id)
    Asset.where(id: asset_ids_with_open_lots).map do |asset|
      open_lots = asset.open_lots
      amount = open_lots.sum(:amount)
      cost_basis = open_lots.sum(:cost_basis)
      OpenPosition.new(asset: asset.symbol, amount: amount, cost_basis: cost_basis)
    end
  end
end
