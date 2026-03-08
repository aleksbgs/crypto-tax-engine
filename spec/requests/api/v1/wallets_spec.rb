require "rails_helper"

RSpec.describe "Api::V1::Wallets", type: :request do
  let(:headers) { { "Content-Type" => "application/json" } }

  describe "GET /api/v1/wallets" do
    it "returns empty array when no wallets" do
      get "/api/v1/wallets"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq([])
    end

    it "returns all wallets" do
      create_list(:wallet, 3)
      get "/api/v1/wallets"
      expect(JSON.parse(response.body).size).to eq(3)
    end
  end

  describe "GET /api/v1/wallets/:id" do
    let(:wallet) { create(:wallet) }

    it "returns the wallet" do
      get "/api/v1/wallets/#{wallet.id}"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(wallet.id)
    end

    it "returns 404 for unknown wallet" do
      get "/api/v1/wallets/99999"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /api/v1/wallets" do
    it "creates a wallet with valid params" do
      post "/api/v1/wallets", params: { wallet: { name: "My Wallet", exchange: "binance" } }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["name"]).to eq("My Wallet")
    end

    it "returns 422 without name" do
      post "/api/v1/wallets", params: { wallet: { exchange: "binance" } }.to_json, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"]).to be_present
    end

    it "returns 422 with unsupported exchange" do
      post "/api/v1/wallets", params: { wallet: { name: "W", exchange: "unknown_exchange" } }.to_json, headers: headers
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "PATCH /api/v1/wallets/:id" do
    let(:wallet) { create(:wallet, name: "Old Name") }

    it "updates the wallet" do
      patch "/api/v1/wallets/#{wallet.id}", params: { wallet: { name: "New Name" } }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["name"]).to eq("New Name")
    end
  end

  describe "DELETE /api/v1/wallets/:id" do
    let!(:wallet) { create(:wallet) }

    it "deletes the wallet and returns 204" do
      expect {
        delete "/api/v1/wallets/#{wallet.id}"
      }.to change(Wallet, :count).by(-1)
      expect(response).to have_http_status(:no_content)
    end

    it "cascades and deletes associated transactions" do
      create(:transaction, wallet: wallet, asset: create(:asset))
      expect {
        delete "/api/v1/wallets/#{wallet.id}"
      }.to change(Transaction, :count).by(-1)
    end
  end

  describe "POST /api/v1/wallets/:id/reconcile" do
    let(:wallet) { create(:wallet) }

    it "enqueues a reconcile job and returns 200" do
      expect(ReconcileTransactionsJob).to receive(:perform_later).with(wallet.id)
      post "/api/v1/wallets/#{wallet.id}/reconcile"
      expect(response).to have_http_status(:ok)
    end
  end
end
