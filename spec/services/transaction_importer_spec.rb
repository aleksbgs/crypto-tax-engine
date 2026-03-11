require "rails_helper"

RSpec.describe TransactionImporter, type: :service do
  let(:wallet) { create(:wallet) }

  def row(overrides = {})
    {
      symbol:    "BTC",
      type:      "buy",
      amount:    "1.0",
      price:     "30000.0",
      fee:       "10.0",
      timestamp: 5.days.ago,
      exchange:  "binance"
    }.merge(overrides)
  end

  describe "#import" do
    it "creates a transaction and asset" do
      expect {
        TransactionImporter.new(wallet).import([row])
      }.to change(Transaction, :count).by(1)
        .and change(Asset, :count).by(1)
    end

    it "returns imported count of 1" do
      result = TransactionImporter.new(wallet).import([row])
      expect(result.imported).to eq(1)
      expect(result.skipped).to eq(0)
      expect(result.errors).to be_empty
    end

    it "reuses existing asset on duplicate symbol" do
      create(:asset, symbol: "BTC")
      expect {
        TransactionImporter.new(wallet).import([row(symbol: "BTC")])
      }.not_to change(Asset, :count)
    end

    it "upcases symbol before lookup" do
      expect {
        TransactionImporter.new(wallet).import([row(symbol: "btc")])
      }.to change(Asset, :count).by(1)

      expect(Asset.last.symbol).to eq("BTC")
    end

    it "imports multiple rows" do
      rows = [row, row(symbol: "ETH")]
      result = TransactionImporter.new(wallet).import(rows)
      expect(result.imported).to eq(2)
    end

    it "skips duplicate tx_hash on same exchange" do
      create(:transaction, wallet: wallet, asset: create(:asset, symbol: "BTC"),
             tx_hash: "abc", exchange: "binance")

      result = TransactionImporter.new(wallet).import([row(tx_hash: "abc", exchange: "binance")])
      expect(result.skipped).to eq(1)
      expect(result.imported).to eq(0)
    end

    it "records error for invalid rows but continues" do
      invalid = row(amount: "-1")
      valid   = row(symbol: "ETH")

      result = TransactionImporter.new(wallet).import([invalid, valid])
      expect(result.errors).not_to be_empty
      expect(result.imported).to eq(1)
    end
  end

  describe "type normalization" do
    {
      "bought"   => "buy",
      "purchase" => "buy",
      "sold"     => "sell",
      "send"     => "transfer",
      "receive"  => "transfer"
    }.each do |raw, expected|
      it "normalizes '#{raw}' to '#{expected}'" do
        result = TransactionImporter.new(wallet).import([row(type: raw)])
        expect(result.errors).to be_empty
        expect(Transaction.last.type).to eq(expected)
      end
    end
  end
end
