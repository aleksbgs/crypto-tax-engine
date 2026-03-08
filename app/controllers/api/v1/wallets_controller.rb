module Api
  module V1
    class WalletsController < ApplicationController
      before_action :set_wallet, only: [:show, :update, :destroy, :reconcile]

      def index
        render json: Wallet.all
      end

      def show
        render json: @wallet
      end

      def create
        wallet = Wallet.new(wallet_params)
        if wallet.save
          render json: wallet, status: :created
        else
          render json: { errors: wallet.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @wallet.update(wallet_params)
          render json: @wallet
        else
          render json: { errors: @wallet.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        @wallet.destroy
        head :no_content
      end

      def reconcile
        ReconcileTransactionsJob.perform_later(@wallet.id)
        render json: { message: "Reconciliation queued for wallet #{@wallet.id}" }
      end

      private

      def set_wallet
        @wallet = Wallet.find(params[:id])
      end

      def wallet_params
        params.require(:wallet).permit(:name, :exchange, :address, :currency)
      end
    end
  end
end
