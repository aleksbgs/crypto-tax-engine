require "csv"

module Exchanges
  class BinanceImporter
    # Handles Binance trade history CSV exports
    # Export from: Account > Order History > Export

    COLUMN_MAP = {
      "Date(UTC)"  => :timestamp,
      "Pair"       => :pair,
      "Side"       => :type,
      "Price"      => :price,
      "Executed"   => :executed,    # e.g. "0.5 BTC"
      "Amount"     => :amount_usd,  # total in quote currency
      "Fee"        => :fee_raw
    }.freeze

    def initialize(wallet, file_path)
      @wallet = wallet
      @file_path = file_path
      @importer = TransactionImporter.new(wallet)
    end

    def import
      data = parse_csv
      @importer.import(data[:rows], parse_errors: data[:parse_errors])
    end

    private

    def parse_csv
      rows = []
      parse_errors = []
      CSV.read(@file_path, headers: true).each_with_index do |row, index|
        parsed = parse_row(row)
        rows << parsed if parsed
      rescue ArgumentError, TypeError => e
        parse_errors << { row_index: index + 1, message: e.message }
      end
      { rows: rows, parse_errors: parse_errors }
    end

    def parse_row(row)
      executed_str = row["Executed"].to_s
      amount, symbol = split_amount(executed_str)
      return nil if amount.nil? || symbol.nil?

      fee_amount, _fee_currency = split_amount(row["Fee"].to_s)

      {
        timestamp: Time.parse(row["Date(UTC)"]),
        symbol: symbol,
        type: row["Side"].to_s.downcase,
        amount: BigDecimal(amount.to_s),
        price: BigDecimal(row["Price"].to_s.gsub(",", "")),
        fee: BigDecimal(fee_amount.to_s),
        exchange: "binance"
      }
    end

    def split_amount(str)
      match = str.strip.match(/\A([\d.]+)\s*([A-Z]+)\z/)
      return [nil, nil] unless match
      [match[1], match[2]]
    end
  end
end
