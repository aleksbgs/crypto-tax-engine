require "rails_helper"

RSpec.describe "Api::V1::Assets", type: :request do
  describe "GET /api/v1/assets" do
    it "returns all assets" do
      create_list(:asset, 3)
      get "/api/v1/assets"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(3)
    end
  end

  describe "GET /api/v1/assets/:id" do
    let(:asset) { create(:asset) }

    it "returns the asset" do
      get "/api/v1/assets/#{asset.id}"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["symbol"]).to eq(asset.symbol)
    end

    it "returns 404 for unknown asset" do
      get "/api/v1/assets/99999"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v1/assets/:id/gains" do
    let(:asset) { create(:asset, symbol: "ETH") }
    let(:tx)    { create(:transaction, asset: asset) }

    before do
      create(:tax_lot, :disposed, asset: asset, source_transaction: tx,
             acquired_at: 2.years.ago, disposed_at: 10.days.ago, gain: 3000)
      create(:tax_lot, :disposed, asset: asset, source_transaction: tx,
             acquired_at: 6.months.ago, disposed_at: 5.days.ago, gain: 1000)
    end

    it "returns total, short-term and long-term gains" do
      get "/api/v1/assets/#{asset.id}/gains"
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body["total_gain"]).to eq("4000.0")
      expect(body["long_term_gain"]).to eq("3000.0")
      expect(body["short_term_gain"]).to eq("1000.0")
      expect(body["lots_count"]).to eq(2)
    end

    it "filters by year param" do
      get "/api/v1/assets/#{asset.id}/gains", params: { year: Date.today.year }
      body = JSON.parse(response.body)
      expect(body["year"]).to eq(Date.today.year)
    end
  end
end
