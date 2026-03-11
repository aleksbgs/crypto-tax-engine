require "rails_helper"

RSpec.describe ReconcileTransactionsJob, type: :job do
  let(:wallet) { create(:wallet) }
  let(:asset)  { create(:asset, symbol: "BTC") }

  before do
    create(:transaction, wallet: wallet, asset: asset, type: "buy",
           amount: 1, price: 30_000, timestamp: 10.days.ago)
    create(:transaction, wallet: wallet, asset: asset, type: "sell",
           amount: 1, price: 40_000, timestamp: 2.days.ago)
  end

  it "creates tax lots after reconciliation" do
    expect { described_class.perform_now(wallet.id) }
      .to change(TaxLot, :count).by_at_least(1)
  end

  it "clears and recreates lots on re-run" do
    described_class.perform_now(wallet.id)
    current_count_after_first = TaxLot.current.count

    described_class.perform_now(wallet.id)
    expect(TaxLot.current.count).to eq(current_count_after_first)
  end

  it "queues on default queue" do
    expect(described_class.new.queue_name).to eq("default")
  end
end
