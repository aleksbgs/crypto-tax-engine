class ReconcileTransactionsJob < ApplicationJob
  queue_as :default

  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  def perform(wallet_id, method: ENV.fetch("COST_BASIS_METHOD", "fifo"))
    wallet = Wallet.find(wallet_id)

    Rails.logger.info "Reconciling transactions for wallet #{wallet.id} (#{wallet.name}) using #{method.upcase}"

    # Clear existing tax lots before recalculating
    asset_ids = wallet.transactions.select(:asset_id).distinct.pluck(:asset_id)
    TaxLot.where(asset_id: asset_ids).delete_all

    wallet.transactions.ordered.group_by(&:asset_id).each do |_asset_id, txs|
      CostBasisCalculator.new(txs, method: method).calculate
    end

    Rails.logger.info "Reconciliation complete for wallet #{wallet.id}"
  end
end
