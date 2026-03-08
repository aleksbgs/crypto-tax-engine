require "rails_helper"

RSpec.describe CostBasisCalculator, type: :service do
  let(:wallet) { create(:wallet) }
  let(:asset)  { create(:asset, symbol: "BTC") }

  def make_tx(type:, amount:, price:, days_ago:, fee: 0)
    create(:transaction,
           wallet: wallet, asset: asset, type: type,
           amount: BigDecimal(amount.to_s),
           price:  BigDecimal(price.to_s),
           fee:    BigDecimal(fee.to_s),
           timestamp: days_ago.days.ago)
  end

  # ── FIFO ────────────────────────────────────────────────────────────────────

  describe "FIFO (default)" do
    it "opens a lot on buy" do
      tx = make_tx(type: "buy", amount: 1, price: 30_000, days_ago: 10)
      expect { CostBasisCalculator.new([tx]).calculate }.to change(TaxLot, :count).by(1)
    end

    it "includes fee in cost basis" do
      tx = make_tx(type: "buy", amount: 1, price: 30_000, fee: 100, days_ago: 10)
      CostBasisCalculator.new([tx]).calculate
      expect(TaxLot.last.cost_basis).to eq(30_100)
    end

    it "closes lot on sell and records correct gain" do
      buy  = make_tx(type: "buy",  amount: 1, price: 30_000, days_ago: 10)
      sell = make_tx(type: "sell", amount: 1, price: 40_000, days_ago: 2)
      CostBasisCalculator.new([buy, sell]).calculate

      lot = TaxLot.closed.last
      expect(lot.gain).to eq(10_000)
      expect(lot.disposed_at).to be_within(1.second).of(sell.timestamp)
    end

    it "records a loss when sell price is lower than cost basis" do
      buy  = make_tx(type: "buy",  amount: 1, price: 50_000, days_ago: 10)
      sell = make_tx(type: "sell", amount: 1, price: 40_000, days_ago: 2)
      CostBasisCalculator.new([buy, sell]).calculate

      expect(TaxLot.closed.last.gain).to eq(-10_000)
    end

    it "applies FIFO ordering — oldest lot sold first" do
      buy1 = make_tx(type: "buy",  amount: 1, price: 20_000, days_ago: 20)
      buy2 = make_tx(type: "buy",  amount: 1, price: 30_000, days_ago: 10)
      sell = make_tx(type: "sell", amount: 1, price: 35_000, days_ago: 2)
      CostBasisCalculator.new([buy1, buy2, sell]).calculate

      # buy1 (20k) sold first → gain = 15k
      expect(TaxLot.closed.first.gain).to eq(15_000)
      expect(TaxLot.open.count).to eq(1)
    end

    it "handles partial lot disposal" do
      buy  = make_tx(type: "buy",  amount: 2, price: 30_000, days_ago: 10)
      sell = make_tx(type: "sell", amount: 1, price: 40_000, days_ago: 2)
      CostBasisCalculator.new([buy, sell]).calculate

      expect(TaxLot.open.count).to eq(1)
      expect(TaxLot.closed.count).to eq(1)
      expect(TaxLot.open.first.amount).to eq(1)
      expect(TaxLot.open.first.cost_basis).to eq(30_000)
    end

    it "handles sell spanning multiple lots" do
      buy1 = make_tx(type: "buy",  amount: 1, price: 20_000, days_ago: 30)
      buy2 = make_tx(type: "buy",  amount: 1, price: 30_000, days_ago: 20)
      sell = make_tx(type: "sell", amount: 2, price: 40_000, days_ago: 2)
      CostBasisCalculator.new([buy1, buy2, sell]).calculate

      expect(TaxLot.open.count).to eq(0)
      expect(TaxLot.closed.count).to eq(2)
      total_gain = TaxLot.closed.sum(:gain)
      # (40k - 20k) + (40k - 30k) = 20k + 10k = 30k
      expect(total_gain).to eq(30_000)
    end

    it "ignores transfer transactions" do
      buy      = make_tx(type: "buy",      amount: 1, price: 30_000, days_ago: 10)
      transfer = make_tx(type: "transfer", amount: 1, price: 30_000, days_ago: 5)
      CostBasisCalculator.new([buy, transfer]).calculate

      expect(TaxLot.count).to eq(1)
      expect(TaxLot.open.count).to eq(1)
    end
  end

  # ── LIFO ────────────────────────────────────────────────────────────────────

  describe "LIFO" do
    it "sells newest lot first" do
      buy1 = make_tx(type: "buy",  amount: 1, price: 20_000, days_ago: 20)
      buy2 = make_tx(type: "buy",  amount: 1, price: 30_000, days_ago: 10)
      sell = make_tx(type: "sell", amount: 1, price: 35_000, days_ago: 2)
      CostBasisCalculator.new([buy1, buy2, sell], method: :lifo).calculate

      # buy2 (30k) sold first under LIFO → gain = 5k
      closed = TaxLot.closed.first
      expect(closed.cost_basis).to eq(30_000)
      expect(closed.gain).to eq(5_000)
    end
  end

  # ── HIFO ────────────────────────────────────────────────────────────────────

  describe "HIFO" do
    it "sells highest-cost lot first (minimizes gain)" do
      buy1 = make_tx(type: "buy",  amount: 1, price: 20_000, days_ago: 20)
      buy2 = make_tx(type: "buy",  amount: 1, price: 40_000, days_ago: 10)
      sell = make_tx(type: "sell", amount: 1, price: 45_000, days_ago: 2)
      CostBasisCalculator.new([buy1, buy2, sell], method: :hifo).calculate

      # buy2 (40k) sold first under HIFO → gain = 5k (not 25k)
      closed = TaxLot.closed.first
      expect(closed.cost_basis).to eq(40_000)
      expect(closed.gain).to eq(5_000)
    end
  end

  # ── Edge cases ───────────────────────────────────────────────────────────────

  describe "edge cases" do
    it "raises ArgumentError for unknown method" do
      expect { CostBasisCalculator.new([], method: :unknown) }.to raise_error(ArgumentError)
    end

    it "processes empty transaction list without error" do
      expect { CostBasisCalculator.new([]).calculate }.not_to raise_error
    end

    it "logs a warning on oversell but does not raise" do
      sell = make_tx(type: "sell", amount: 1, price: 40_000, days_ago: 2)
      expect(Rails.logger).to receive(:warn).with(/Oversold/)
      CostBasisCalculator.new([sell]).calculate
    end
  end
end
