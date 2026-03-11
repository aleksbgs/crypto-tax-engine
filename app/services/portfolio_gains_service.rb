# Aggregates realized gains across all assets (portfolio-level).
# Optionally filters by tax year and returns a per-asset breakdown.
class PortfolioGainsService
  PortfolioGainsReport = Struct.new(
    :total_gain,
    :short_term_gain,
    :long_term_gain,
    :by_asset,
    :year,
    keyword_init: true
  )

  def initialize(year: nil)
    @year = year
  end

  def call
    by_asset = assets_with_closed_lots.map do |asset|
      report = GainCalculator.new(asset).calculate(year: @year)
      {
        asset: asset.symbol,
        total_gain: report.total_gain,
        short_term_gain: report.short_term_gain,
        long_term_gain: report.long_term_gain,
        lots_count: report.lots.size
      }
    end

    total_gain = by_asset.sum { |h| h[:total_gain] }
    short_term_gain = by_asset.sum { |h| h[:short_term_gain] }
    long_term_gain = by_asset.sum { |h| h[:long_term_gain] }

    PortfolioGainsReport.new(
      total_gain: total_gain,
      short_term_gain: short_term_gain,
      long_term_gain: long_term_gain,
      by_asset: by_asset,
      year: @year
    )
  end

  private

  def assets_with_closed_lots
    Asset.joins(:tax_lots).merge(TaxLot.closed).distinct
  end
end
