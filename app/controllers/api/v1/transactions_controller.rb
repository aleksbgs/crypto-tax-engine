module Api
  module V1
    class TransactionsController < ApplicationController
      before_action :set_wallet

      def index
        render json: @wallet.transactions.ordered
      end

      def create
        result = TransactionImporter.new(@wallet).import([transaction_params.to_h.symbolize_keys])
        if result.errors.empty?
          render json: { imported: result.imported }, status: :created
        else
          render json: { errors: result.errors }, status: :unprocessable_entity
        end
      end

      def import
        unless params[:file]
          return render json: { error: "No file provided" }, status: :bad_request
        end

        exchange = @wallet.exchange.to_s.downcase
        importer_class = case exchange
                         when "binance"  then Exchanges::BinanceImporter
                         when "coinbase" then Exchanges::CoinbaseImporter
                         else return render json: { error: "Unsupported exchange: #{exchange}" }, status: :bad_request
                         end

        result = importer_class.new(@wallet, params[:file].tempfile.path).import
        render json: { imported: result.imported, skipped: result.skipped, errors: result.errors }
      end

      private

      def set_wallet
        @wallet = Wallet.find(params[:wallet_id])
      end

      def transaction_params
        params.require(:transaction).permit(:symbol, :type, :amount, :price, :fee, :timestamp, :exchange, :tx_hash)
      end
    end
  end
end
