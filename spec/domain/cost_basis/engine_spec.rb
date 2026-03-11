require "rails_helper"

RSpec.describe CostBasis::Engine, type: :service do
  def event(id:, type:, amount:, total_cost:, proceeds:, timestamp:, asset_id: 1)
    CostBasis::TransactionEvent.new(
      id: id, type: type, amount: amount, total_cost: total_cost,
      proceeds: proceeds, timestamp: timestamp, asset_id: asset_id
    )
  end

  it "opens a lot on buy" do
    ev = event(id: 1, type: "buy", amount: 1, total_cost: 30_000, proceeds: 30_000, timestamp: 10.days.ago)
    result = described_class.new([ev], method: :fifo).run
    expect(result.size).to eq(1)
    expect(result.first.open?).to be true
    expect(result.first.amount).to eq(1)
    expect(result.first.cost_basis).to eq(30_000)
  end

  it "closes lot on sell and computes gain" do
    buy_ev  = event(id: 1, type: "buy",  amount: 1, total_cost: 30_000, proceeds: 30_000, timestamp: 10.days.ago)
    sell_ev = event(id: 2, type: "sell", amount: 1, total_cost: 0, proceeds: 40_000, timestamp: 2.days.ago)
    result = described_class.new([buy_ev, sell_ev], method: :fifo).run
    closed = result.reject(&:open?)
    expect(closed.size).to eq(1)
    expect(closed.first.gain).to eq(10_000)
  end

  it "applies FIFO ordering" do
    buy1 = event(id: 1, type: "buy", amount: 1, total_cost: 20_000, proceeds: 20_000, timestamp: 20.days.ago)
    buy2 = event(id: 2, type: "buy", amount: 1, total_cost: 30_000, proceeds: 30_000, timestamp: 10.days.ago)
    sell = event(id: 3, type: "sell", amount: 1, total_cost: 0, proceeds: 35_000, timestamp: 2.days.ago)
    result = described_class.new([buy1, buy2, sell], method: :fifo).run
    closed = result.reject(&:open?)
    expect(closed.first.cost_basis).to eq(20_000)
    expect(closed.first.gain).to eq(15_000)
    expect(result.select(&:open?).first.cost_basis).to eq(30_000)
  end

  it "raises ArgumentError for unknown method" do
    expect { described_class.new([], method: :invalid).run }.to raise_error(ArgumentError)
  end
end
