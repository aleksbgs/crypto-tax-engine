require "rails_helper"

RSpec.describe Transaction, type: :model do
  describe "validations" do
    subject { build(:transaction) }

    it { should belong_to(:wallet) }
    it { should belong_to(:asset) }
    it { should have_many(:tax_lots) }
    it { should validate_inclusion_of(:type).in_array(Transaction::TYPES) }
    it { should validate_numericality_of(:amount).is_greater_than(0) }
    it { should validate_numericality_of(:price).is_greater_than(0) }
    it { should validate_numericality_of(:fee).is_greater_than_or_equal_to(0) }
    it { should validate_presence_of(:timestamp) }
  end

  describe "#total_cost" do
    it "returns amount * price + fee" do
      tx = build(:transaction, amount: 2, price: 100, fee: 5)
      expect(tx.total_cost).to eq(205)
    end

    it "returns amount * price when fee is zero" do
      tx = build(:transaction, amount: 1, price: 50_000, fee: 0)
      expect(tx.total_cost).to eq(50_000)
    end
  end

  describe "#proceeds" do
    it "returns amount * price" do
      tx = build(:transaction, amount: 2, price: 100)
      expect(tx.proceeds).to eq(200)
    end
  end

  describe "scopes" do
    let(:wallet) { create(:wallet) }
    let(:asset)  { create(:asset) }

    let!(:buy)      { create(:transaction, :buy,      wallet: wallet, asset: asset, timestamp: 3.days.ago) }
    let!(:sell)     { create(:transaction, :sell,     wallet: wallet, asset: asset, timestamp: 2.days.ago) }
    let!(:transfer) { create(:transaction, :transfer, wallet: wallet, asset: asset, timestamp: 1.day.ago) }

    it "filters buys" do
      expect(Transaction.buys).to contain_exactly(buy)
    end

    it "filters sells" do
      expect(Transaction.sells).to contain_exactly(sell)
    end

    it "filters transfers" do
      expect(Transaction.transfers).to contain_exactly(transfer)
    end

    it "ordered returns transactions sorted by timestamp ascending" do
      expect(Transaction.ordered.to_a).to eq([buy, sell, transfer])
    end
  end

  describe "tx_hash uniqueness" do
    let(:wallet) { create(:wallet) }
    let(:asset)  { create(:asset) }

    it "allows same tx_hash on different exchanges" do
      create(:transaction, wallet: wallet, asset: asset, tx_hash: "abc123", exchange: "binance")
      dup = build(:transaction, wallet: wallet, asset: asset, tx_hash: "abc123", exchange: "coinbase")
      expect(dup).to be_valid
    end

    it "rejects duplicate tx_hash on same exchange" do
      create(:transaction, wallet: wallet, asset: asset, tx_hash: "abc123", exchange: "binance")
      dup = build(:transaction, wallet: wallet, asset: asset, tx_hash: "abc123", exchange: "binance")
      expect(dup).not_to be_valid
    end
  end
end
