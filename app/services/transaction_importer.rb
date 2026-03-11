class TransactionImporter
  ImportResult = Struct.new(:imported, :skipped, :errors, :parse_errors, keyword_init: true)

  def initialize(wallet)
    @wallet = wallet
  end

  def import(rows, parse_errors: [])
    result = ImportResult.new(imported: 0, skipped: 0, errors: [], parse_errors: parse_errors.to_a)

    rows.each_with_index do |row, index|
      import_row(row, index, result)
    end

    result
  end

  private

  def import_row(row, index, result)
    asset = Asset.find_or_create_by!(symbol: row[:symbol].to_s.upcase)

    tx = Transaction.new(
      wallet: @wallet,
      asset: asset,
      type: normalize_type(row[:type]),
      amount: row[:amount],
      price: row[:price],
      fee: row[:fee] || 0,
      timestamp: row[:timestamp],
      exchange: row[:exchange] || @wallet.exchange,
      tx_hash: row[:tx_hash]
    )

    if tx.save
      result.imported += 1
    else
      result.errors << { row_index: index, message: tx.errors.full_messages.join(", ") }
      result.skipped += 1
    end
  rescue ActiveRecord::RecordNotUnique
    result.skipped += 1
  rescue ActiveRecord::RecordInvalid => e
    result.errors << { row_index: index, message: e.message }
    result.skipped += 1
  end

  def normalize_type(raw)
    mapping = {
      "buy" => "buy", "bought" => "buy", "purchase" => "buy",
      "sell" => "sell", "sold" => "sell",
      "transfer" => "transfer", "send" => "transfer", "receive" => "transfer"
    }
    mapping.fetch(raw.to_s.downcase, raw.to_s.downcase)
  end
end
