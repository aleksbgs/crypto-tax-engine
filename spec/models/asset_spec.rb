require "rails_helper"

RSpec.describe Asset, type: :model do
  describe "validations" do
    subject { build(:asset) }

    it { should validate_presence_of(:symbol) }
    it { should validate_uniqueness_of(:symbol).case_insensitive }
    it { should have_many(:transactions) }
    it { should have_many(:tax_lots) }
  end

  describe "symbol normalization" do
    it "upcases symbol before save" do
      asset = create(:asset, symbol: "btc")
      expect(asset.symbol).to eq("BTC")
    end

    it "upcases mixed-case symbol" do
      asset = create(:asset, symbol: "eTh")
      expect(asset.symbol).to eq("ETH")
    end
  end

  describe "#open_lots" do
    let(:asset) { create(:asset) }
    let(:tx)    { create(:transaction, asset: asset) }

    it "returns only undisposed lots ordered by acquired_at" do
      open1 = create(:tax_lot, asset: asset, source_transaction: tx, acquired_at: 3.months.ago)
      open2 = create(:tax_lot, asset: asset, source_transaction: tx, acquired_at: 1.month.ago)
      create(:tax_lot, :disposed, asset: asset, source_transaction: tx)

      expect(asset.open_lots).to eq([open1, open2])
    end
  end

  describe "#total_gain" do
    let(:asset) { create(:asset) }
    let(:tx)    { create(:transaction, asset: asset) }

    it "sums gain of all closed lots" do
      create(:tax_lot, :disposed, asset: asset, source_transaction: tx, gain: 1000)
      create(:tax_lot, :disposed, asset: asset, source_transaction: tx, gain: 500)
      create(:tax_lot, asset: asset, source_transaction: tx, gain: nil)

      expect(asset.total_gain).to eq(1500)
    end

    it "returns 0 when no closed lots" do
      create(:tax_lot, asset: asset, source_transaction: tx)
      expect(asset.total_gain).to eq(0)
    end
  end
end
