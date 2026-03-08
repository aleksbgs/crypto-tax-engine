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
      rows = parse_csv
      @importer.import(rows)
    end

    private

    def parse_csv
      # Coinbase CSVs have a few header lines before the actual data
      lines = File.readlines(@file_path)
      data_start = lines.index { |l| l.start_with?("Timestamp") }
      return [] if data_start.nil?

      csv_data = lines[data_start..].join
      CSV.parse(csv_data, headers: true).map do |row|
        parse_row(row)
      end.compact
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
    rescue ArgumentError, TypeError => e
      Rails.logger.warn "CoinbaseImporter: skipping malformed row — #{e.message}"
      nil
    end
  end
end
