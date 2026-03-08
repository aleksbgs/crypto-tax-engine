require "rails_helper"

RSpec.describe "Api::V1::Transactions", type: :request do
  let(:headers) { { "Content-Type" => "application/json" } }
  let(:wallet)  { create(:wallet) }
  let(:asset)   { create(:asset, symbol: "BTC") }

  describe "GET /api/v1/wallets/:wallet_id/transactions" do
    it "returns empty array when wallet has no transactions" do
      get "/api/v1/wallets/#{wallet.id}/transactions"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq([])
    end

    it "returns transactions ordered by timestamp" do
      t1 = create(:transaction, wallet: wallet, asset: asset, timestamp: 3.days.ago)
      t2 = create(:transaction, wallet: wallet, asset: asset, timestamp: 1.day.ago)
      get "/api/v1/wallets/#{wallet.id}/transactions"
      ids = JSON.parse(response.body).map { |t| t["id"] }
      expect(ids).to eq([t1.id, t2.id])
    end

    it "returns 404 for unknown wallet" do
      get "/api/v1/wallets/99999/transactions"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /api/v1/wallets/:wallet_id/transactions" do
    let(:valid_params) do
      {
        transaction: {
          symbol: "BTC", type: "buy",
          amount: "0.5", price: "60000",
          fee: "10", timestamp: "2024-01-15T10:00:00Z"
        }
      }.to_json
    end

    it "imports transaction and returns 201" do
      post "/api/v1/wallets/#{wallet.id}/transactions", params: valid_params, headers: headers
      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["imported"]).to eq(1)
    end

    it "creates the asset automatically" do
      expect {
        post "/api/v1/wallets/#{wallet.id}/transactions", params: valid_params, headers: headers
      }.to change(Asset, :count).by(1)
    end
  end
end
