# Persists the result of CostBasis::Engine to TaxLot records.
# Expects lot states from Engine#run and creates/updates TaxLot for the given asset.
module CostBasis
  class Persistence
    def initialize(asset)
      @asset = asset
    end

    def persist(lot_states)
      lot_states.each do |lot|
        if lot.open?
          TaxLot.create!(
            asset: @asset,
            transaction_id: lot.source_transaction_id,
            amount: lot.amount,
            cost_basis: lot.cost_basis,
            acquired_at: lot.acquired_at
          )
        else
          TaxLot.create!(
            asset: @asset,
            transaction_id: lot.source_transaction_id,
            amount: lot.amount,
            cost_basis: lot.cost_basis,
            acquired_at: lot.acquired_at,
            disposed_at: lot.disposed_at,
            gain: lot.gain
          )
        end
      end
    end
  end
end
