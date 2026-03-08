require "rails_helper"

RSpec.describe "Api::V1::TaxLots", type: :request do
  let(:asset) { create(:asset) }
  let(:tx)    { create(:transaction, asset: asset) }

  describe "GET /api/v1/tax_lots" do
    let!(:open_lot)   { create(:tax_lot, asset: asset, source_transaction: tx) }
    let!(:closed_lot) { create(:tax_lot, :disposed, asset: asset, source_transaction: tx) }

    it "returns all tax lots" do
      get "/api/v1/tax_lots"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).size).to eq(2)
    end

    it "filters by status=open" do
      get "/api/v1/tax_lots", params: { status: "open" }
      ids = JSON.parse(response.body).map { |l| l["id"] }
      expect(ids).to contain_exactly(open_lot.id)
    end

    it "filters by status=closed" do
      get "/api/v1/tax_lots", params: { status: "closed" }
      ids = JSON.parse(response.body).map { |l| l["id"] }
      expect(ids).to contain_exactly(closed_lot.id)
    end

    it "filters by asset_id" do
      other_asset = create(:asset)
      other_tx    = create(:transaction, asset: other_asset)
      create(:tax_lot, asset: other_asset, source_transaction: other_tx)

      get "/api/v1/tax_lots", params: { asset_id: asset.id }
      ids = JSON.parse(response.body).map { |l| l["id"] }
      expect(ids).to contain_exactly(open_lot.id, closed_lot.id)
    end
  end

  describe "GET /api/v1/tax_lots/:id" do
    let(:lot) { create(:tax_lot, asset: asset, source_transaction: tx) }

    it "returns the tax lot" do
      get "/api/v1/tax_lots/#{lot.id}"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)["id"]).to eq(lot.id)
    end

    it "returns 404 for unknown lot" do
      get "/api/v1/tax_lots/99999"
      expect(response).to have_http_status(:not_found)
    end
  end
end
