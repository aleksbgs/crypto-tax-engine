require "rails_helper"

RSpec.describe TaxLot, type: :model do
  describe "validations" do
    subject { build(:tax_lot) }

    it { should belong_to(:asset) }
    it { should belong_to(:source_transaction) }
    it { should validate_presence_of(:acquired_at) }
    it { should validate_numericality_of(:amount).is_greater_than(0) }
    it { should validate_numericality_of(:cost_basis).is_greater_than_or_equal_to(0) }
  end

  describe "scopes" do
    let(:asset) { create(:asset) }
    let(:tx)    { create(:transaction, asset: asset) }

    let!(:open_lot)   { create(:tax_lot, asset: asset, source_transaction: tx, disposed_at: nil) }
    let!(:closed_lot) { create(:tax_lot, :disposed, asset: asset, source_transaction: tx) }

    it "open returns only undisposed lots" do
      expect(TaxLot.open).to contain_exactly(open_lot)
    end

    it "closed returns only disposed lots" do
      expect(TaxLot.closed).to contain_exactly(closed_lot)
    end

    describe "ordering scopes" do
      let(:asset2) { create(:asset) }
      let(:tx2)    { create(:transaction, asset: asset2) }

      let!(:early_lot)  { create(:tax_lot, asset: asset2, source_transaction: tx2, acquired_at: 3.years.ago, cost_basis: 500) }
      let!(:middle_lot) { create(:tax_lot, asset: asset2, source_transaction: tx2, acquired_at: 2.years.ago, cost_basis: 1500) }
      let!(:recent_lot) { create(:tax_lot, asset: asset2, source_transaction: tx2, acquired_at: 1.year.ago,  cost_basis: 1000) }

      it "fifo orders oldest first" do
        expect(TaxLot.where(asset: asset2).fifo.first).to eq(early_lot)
      end

      it "lifo orders newest first" do
        expect(TaxLot.where(asset: asset2).lifo.first).to eq(recent_lot)
      end

      it "hifo orders highest cost basis first" do
        expect(TaxLot.where(asset: asset2).hifo.first).to eq(middle_lot)
      end
    end
  end

  describe "#long_term?" do
    it "is true when held over 365 days" do
      lot = build(:tax_lot, acquired_at: 400.days.ago, disposed_at: 1.day.ago)
      expect(lot.long_term?).to be true
    end

    it "is false when held exactly 365 days" do
      lot = build(:tax_lot, acquired_at: 365.days.ago, disposed_at: Time.current)
      expect(lot.long_term?).to be false
    end

    it "is false when held under 365 days" do
      lot = build(:tax_lot, acquired_at: 100.days.ago, disposed_at: 1.day.ago)
      expect(lot.long_term?).to be false
    end

    it "is false when not yet disposed" do
      lot = build(:tax_lot, acquired_at: 2.years.ago, disposed_at: nil)
      expect(lot.long_term?).to be false
    end
  end

  describe "#short_term?" do
    it "is true when held under 365 days" do
      lot = build(:tax_lot, acquired_at: 100.days.ago, disposed_at: 1.day.ago)
      expect(lot.short_term?).to be true
    end
  end

  describe "#cost_per_unit" do
    it "divides cost_basis by amount" do
      lot = build(:tax_lot, cost_basis: 3000, amount: 0.1)
      expect(lot.cost_per_unit).to eq(30_000)
    end
  end

  describe "#unrealized_gain" do
    it "returns positive gain when price rose" do
      lot = build(:tax_lot, amount: 2, cost_basis: 40_000)
      expect(lot.unrealized_gain(25_000)).to eq(10_000)
    end

    it "returns negative gain when price dropped" do
      lot = build(:tax_lot, amount: 1, cost_basis: 50_000)
      expect(lot.unrealized_gain(40_000)).to eq(-10_000)
    end
  end
end
