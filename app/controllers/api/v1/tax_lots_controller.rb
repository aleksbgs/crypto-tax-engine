module Api
  module V1
    class TaxLotsController < ApplicationController
      before_action :set_tax_lot, only: [:show]

      def index
        lots = TaxLot.all
        lots = lots.where(asset_id: params[:asset_id]) if params[:asset_id]
        lots = lots.open  if params[:status] == "open"
        lots = lots.closed if params[:status] == "closed"
        render json: lots
      end

      def show
        render json: @tax_lot
      end

      private

      def set_tax_lot
        @tax_lot = TaxLot.find(params[:id])
      end
    end
  end
end
