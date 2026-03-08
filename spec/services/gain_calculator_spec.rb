require "rails_helper"

RSpec.describe GainCalculator, type: :service do
  let(:asset) { create(:asset, symbol: "ETH") }

  def make_lot(acquired_days_ago:, disposed_days_ago:, cost_basis:, gain:)
    tx = create(:transaction, asset: asset, type: "buy",
                timestamp: acquired_days_ago.days.ago)
    create(:tax_lot,
           asset: asset,
           source_transaction: tx,
           amount: BigDecimal("1"),
           cost_basis: BigDecimal(cost_basis.to_s),
           acquired_at: acquired_days_ago.days.ago,
           disposed_at: disposed_days_ago.days.ago,
           gain: BigDecimal(gain.to_s))
  end

  describe "#calculate" do
    before do
      make_lot(acquired_days_ago: 400, disposed_days_ago: 10, cost_basis: 2000, gain: 1000)  # long-term
      make_lot(acquired_days_ago: 100, disposed_days_ago: 5,  cost_basis: 2500, gain: 500)   # short-term
    end

    it "returns correct total gain" do
      report = GainCalculator.new(asset).calculate
      expect(report.total_gain).to eq(1500)
    end

    it "separates short and long-term gains" do
      report = GainCalculator.new(asset).calculate
      expect(report.long_term_gain).to eq(1000)
      expect(report.short_term_gain).to eq(500)
    end
  end

  describe "#calculate with year filter" do
    before do
      make_lot(acquired_days_ago: 800, disposed_days_ago: 400, cost_basis: 1000, gain: 2000)
      make_lot(acquired_days_ago: 100, disposed_days_ago: 5,   cost_basis: 2500, gain: 300)
    end

    it "filters by year" do
      report = GainCalculator.new(asset).calculate(year: Date.today.year)
      expect(report.total_gain).to eq(300)
    end
  end
end
