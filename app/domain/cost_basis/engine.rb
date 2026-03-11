# Pure cost-basis calculation: no database, no side effects.
# Takes a list of transaction events and method (fifo/lifo/hifo), returns a list of lot states.
module CostBasis
  class Engine
    METHODS = %w[fifo lifo hifo].freeze

    def initialize(events, method: :fifo, logger: nil)
      @events = events.sort_by { |e| e.timestamp }
      @method = method.to_s.downcase
      @logger = logger
      raise ArgumentError, "Unknown method: #{@method}" unless METHODS.include?(@method)
    end

    def run
      open_lots = []
      closed_lots = []

      @events.each do |event|
        if event.buy?
          open_lots << LotState.new(
            amount: event.amount,
            cost_basis: event.total_cost,
            acquired_at: event.timestamp,
            source_transaction_id: event.id
          )
        elsif event.sell?
          remaining = event.amount
          proceeds_per_unit = event.proceeds / event.amount

          ordered(open_lots).each do |lot|
            break if remaining <= 0 || !lot.open?

            disposed_amount = [lot.amount, remaining].min
            proportion = disposed_amount / lot.amount
            realized_cost = lot.cost_basis * proportion
            proceeds = proceeds_per_unit * disposed_amount
            gain = proceeds - realized_cost

            if disposed_amount < lot.amount
              lot.amount -= disposed_amount
              lot.cost_basis -= realized_cost

              closed_lots << LotState.new(
                amount: disposed_amount,
                cost_basis: realized_cost,
                acquired_at: lot.acquired_at,
                source_transaction_id: event.id,
                disposed_at: event.timestamp,
                gain: gain
              )
            else
              lot.disposed_at = event.timestamp
              lot.gain = gain
              closed_lots << lot
              open_lots.delete(lot)
            end

            remaining -= disposed_amount
          end

          if remaining > 0 && @logger
            @logger.warn "Oversold by #{remaining} units in tx #{event.id}"
          end
        end
      end

      open_lots + closed_lots
    end

    private

    def ordered(lots)
      case @method
      when "fifo" then lots.sort_by(&:acquired_at)
      when "lifo" then lots.sort_by { |l| -l.acquired_at.to_i }
      when "hifo" then lots.sort_by { |l| -l.cost_basis }
      else lots
      end
    end
  end
end
