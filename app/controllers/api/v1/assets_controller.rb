module Api
  module V1
    class AssetsController < ApplicationController
      before_action :set_asset, only: [:show, :gains]

      def index
        render json: Asset.all
      end

      def show
        render json: @asset
      end

      def gains
        year = params[:year]&.to_i
        report = GainCalculator.new(@asset).calculate(year: year)
        render json: {
          asset: @asset.symbol,
          year: year,
          total_gain: report.total_gain,
          short_term_gain: report.short_term_gain,
          long_term_gain: report.long_term_gain,
          lots_count: report.lots.size
        }
      end

      private

      def set_asset
        @asset = Asset.find(params[:id])
      end
    end
  end
end
