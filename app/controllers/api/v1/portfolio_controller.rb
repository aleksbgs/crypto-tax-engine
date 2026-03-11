module Api
  module V1
    class PortfolioController < ApplicationController
      def gains
        year = params[:year]&.to_i
        report = PortfolioGainsService.new(year: year).call
        render json: {
          year: report.year,
          total_gain: report.total_gain,
          short_term_gain: report.short_term_gain,
          long_term_gain: report.long_term_gain,
          by_asset: report.by_asset
        }
      end

      def open_positions
        positions = PortfolioOpenPositionsService.new.call
        render json: positions.map { |p| { asset: p.asset, amount: p.amount, cost_basis: p.cost_basis } }
      end

      def unrealized_gains
        prices = params[:prices].presence || {}
        result = PortfolioUnrealizedGainsService.new(prices).call
        render json: result
      end
    end
  end
end
