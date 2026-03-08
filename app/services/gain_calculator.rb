class GainCalculator
  GainReport = Struct.new(
    :asset,
    :total_gain,
    :short_term_gain,
    :long_term_gain,
    :lots,
    keyword_init: true
  )

  def initialize(asset)
    @asset = asset
  end

  def calculate(year: nil)
    lots = closed_lots(year)

    short_term = lots.select(&:short_term?).sum(&:gain)
    long_term  = lots.select(&:long_term?).sum(&:gain)

    GainReport.new(
      asset: @asset,
      total_gain: short_term + long_term,
      short_term_gain: short_term,
      long_term_gain: long_term,
      lots: lots
    )
  end

  def calculate_all_years
    disposed_years.map { |year| [year, calculate(year: year)] }.to_h
  end

  private

  def closed_lots(year)
    scope = @asset.tax_lots.closed
    scope = scope.where("EXTRACT(year FROM disposed_at) = ?", year) if year
    scope.to_a
  end

  def disposed_years
    @asset.tax_lots
          .closed
          .distinct
          .pluck(Arel.sql("EXTRACT(year FROM disposed_at)::integer"))
          .sort
  end
end
