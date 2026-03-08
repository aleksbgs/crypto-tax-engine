require "rails_helper"

RSpec.describe Wallet, type: :model do
  describe "validations" do
    it { should validate_presence_of(:name) }
    it { should have_many(:transactions).dependent(:destroy) }
    it { should validate_inclusion_of(:exchange).in_array(Wallet::SUPPORTED_EXCHANGES).allow_nil }
  end

  describe "defaults" do
    it "sets currency to USD by default" do
      wallet = create(:wallet)
      expect(wallet.currency).to eq("USD")
    end
  end

  describe "#assets" do
    let(:wallet) { create(:wallet) }
    let(:btc)    { create(:asset, :btc) }
    let(:eth)    { create(:asset, :eth) }

    it "returns distinct assets with transactions in this wallet" do
      create(:transaction, wallet: wallet, asset: btc)
      create(:transaction, wallet: wallet, asset: btc)
      create(:transaction, wallet: wallet, asset: eth)

      expect(wallet.assets).to contain_exactly(btc, eth)
    end

    it "does not return assets from other wallets" do
      other_wallet = create(:wallet)
      create(:transaction, wallet: other_wallet, asset: btc)

      expect(wallet.assets).to be_empty
    end
  end

  describe "#total_value_usd" do
    let(:wallet) { create(:wallet) }
    let(:asset)  { create(:asset) }

    it "sums amount * price for all buys" do
      create(:transaction, wallet: wallet, asset: asset, type: "buy", amount: 2, price: 1000)
      create(:transaction, wallet: wallet, asset: asset, type: "buy", amount: 1, price: 500)

      expect(wallet.total_value_usd).to eq(2500)
    end

    it "ignores sells and transfers" do
      create(:transaction, wallet: wallet, asset: asset, type: "sell",     amount: 1, price: 1000)
      create(:transaction, wallet: wallet, asset: asset, type: "transfer", amount: 1, price: 1000)

      expect(wallet.total_value_usd).to eq(0)
    end
  end
end
