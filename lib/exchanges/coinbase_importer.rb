require "csv"

module Exchanges
  class CoinbaseImporter
    # Handles Coinbase transaction history CSV exports
    # Export from: Assets > Generate Report > Transactions

    TRANSACTION_TYPE_MAP = {
      "Buy"            => "buy",
      "Sell"           => "sell",
      "Send"           => "transfer",
      "Receive"        => "transfer",
      "Convert"        => "sell",    # treated as sell for tax purposes
      "Rewards Income" => "buy"      # treated as buy at market price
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
      lines = File.readlines(@file_path)
      data_start = lines.index { |l| l.start_with?("Timestamp") }
      return { rows: [], parse_errors: [] } if data_start.nil?

      csv_data = lines[data_start..].join
      rows = []
      parse_errors = []
      CSV.parse(csv_data, headers: true).each_with_index do |row, index|
        parsed = parse_row(row)
        rows << parsed if parsed
      rescue ArgumentError, TypeError => e
        parse_errors << { row_index: index + 1, message: e.message }
      end
      { rows: rows, parse_errors: parse_errors }
    end

    def parse_row(row)
      type_raw = row["Transaction Type"].to_s.strip
      type = TRANSACTION_TYPE_MAP[type_raw]
      return nil if type.nil?

      quantity = row["Quantity Transacted"].to_s.strip
      spot_price = row["Spot Price at Transaction"].to_s.gsub(/[^\d.]/, "")
      fees = row["Fees and/or Spread"].to_s.gsub(/[^\d.]/, "")

      {
        timestamp: Time.parse(row["Timestamp"]),
        symbol: row["Asset"].to_s.strip,
        type: type,
        amount: BigDecimal(quantity),
        price: BigDecimal(spot_price.presence || "0"),
        fee: BigDecimal(fees.presence || "0"),
        tx_hash: row["ID"].presence,
        exchange: "coinbase"
      }
    rescue ArgumentError, TypeError
      raise
    end
  end
end
