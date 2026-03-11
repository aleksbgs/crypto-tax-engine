require "rails_helper"

RSpec.describe "Api::V1::Portfolio", type: :request do
  describe "GET /api/v1/portfolio/gains" do
    let(:asset_btc) { create(:asset, symbol: "BTC") }
    let(:asset_eth) { create(:asset, symbol: "ETH") }
    let(:tx_btc) { create(:transaction, asset: asset_btc) }
    let(:tx_eth) { create(:transaction, asset: asset_eth) }

    before do
      create(:tax_lot, :disposed, asset: asset_btc, source_transaction: tx_btc,
             acquired_at: 2.years.ago, disposed_at: 10.days.ago, gain: 3000)
      create(:tax_lot, :disposed, asset: asset_btc, source_transaction: tx_btc,
             acquired_at: 6.months.ago, disposed_at: 5.days.ago, gain: 1000)
      create(:tax_lot, :disposed, asset: asset_eth, source_transaction: tx_eth,
             acquired_at: 1.year.ago, disposed_at: 3.days.ago, gain: 500)
    end

    it "returns portfolio-level realized gains and per-asset breakdown" do
      get "/api/v1/portfolio/gains"
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body["total_gain"]).to be_present
      expect(body["short_term_gain"]).to be_present
      expect(body["long_term_gain"]).to be_present
      expect(body["by_asset"]).to be_an(Array)
      expect(body["by_asset"].size).to eq(2)

      btc_entry = body["by_asset"].find { |a| a["asset"] == "BTC" }
      expect(btc_entry["total_gain"]).to be_present
      expect(btc_entry["lots_count"]).to eq(2)

      eth_entry = body["by_asset"].find { |a| a["asset"] == "ETH" }
      expect(eth_entry["total_gain"]).to be_present
      expect(eth_entry["lots_count"]).to eq(1)
    end

    it "filters by year when year param is provided" do
      get "/api/v1/portfolio/gains", params: { year: Date.current.year }
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["year"]).to eq(Date.current.year)
    end

    it "returns empty by_asset when no closed lots exist" do
      TaxLot.delete_all
      get "/api/v1/portfolio/gains"
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["by_asset"]).to eq([])
    end
  end

  describe "GET /api/v1/portfolio/open_positions" do
    let(:asset) { create(:asset, symbol: "BTC") }
    let(:tx) { create(:transaction, asset: asset) }

    it "returns open positions with amount and cost_basis per asset" do
      create(:tax_lot, asset: asset, source_transaction: tx, amount: 0.5, cost_basis: 15_000, acquired_at: 1.month.ago)
      create(:tax_lot, asset: asset, source_transaction: tx, amount: 0.3, cost_basis: 9_000, acquired_at: 2.weeks.ago)

      get "/api/v1/portfolio/open_positions"
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body.size).to eq(1)
      expect(body[0]["asset"]).to eq("BTC")
      expect(body[0]["amount"].to_s).to match(/\A0\.8\z/)
      expect(body[0]["cost_basis"].to_s).to match(/\A24000(\.0)?\z/)
    end

    it "returns empty array when no open lots exist" do
      get "/api/v1/portfolio/open_positions"
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq([])
    end
  end

  describe "POST /api/v1/portfolio/unrealized_gains" do
    let(:asset_btc) { create(:asset, symbol: "BTC") }
    let(:asset_eth) { create(:asset, symbol: "ETH") }
    let(:tx_btc) { create(:transaction, asset: asset_btc) }
    let(:tx_eth) { create(:transaction, asset: asset_eth) }

    before do
      create(:tax_lot, asset: asset_btc, source_transaction: tx_btc, amount: 1, cost_basis: 30_000, acquired_at: 1.month.ago)
      create(:tax_lot, asset: asset_eth, source_transaction: tx_eth, amount: 2, cost_basis: 6_000, acquired_at: 2.weeks.ago)
    end

    it "returns unrealized gain per asset and total when prices are provided" do
      post "/api/v1/portfolio/unrealized_gains",
           params: { prices: { BTC: "50000", ETH: "3500" } },
           as: :json
      expect(response).to have_http_status(:ok)

      body = JSON.parse(response.body)
      expect(body["by_asset"]).to be_an(Array)
      expect(body["by_asset"].size).to eq(2)
      expect(body["total_unrealized_gain"]).to be_present

      btc_entry = body["by_asset"].find { |a| a["asset"] == "BTC" }
      expect(btc_entry["current_price"].to_s).to match(/\A50000(\.0)?\z/)
      expect(btc_entry["unrealized_gain"].to_s).to match(/\A20000(\.0)?\z/)

      eth_entry = body["by_asset"].find { |a| a["asset"] == "ETH" }
      expect(eth_entry["unrealized_gain"].to_s).to match(/\A1000(\.0)?\z/)
    end

    it "omits assets with no price from by_asset" do
      post "/api/v1/portfolio/unrealized_gains",
           params: { prices: { BTC: "50000" } },
           as: :json
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["by_asset"].map { |a| a["asset"] }).to eq(["BTC"])
    end

    it "returns empty by_asset and zero total when prices empty" do
      post "/api/v1/portfolio/unrealized_gains", params: { prices: {} }, as: :json
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body["by_asset"]).to eq([])
      expect(body["total_unrealized_gain"].to_s).to eq("0")
    end
  end
end
