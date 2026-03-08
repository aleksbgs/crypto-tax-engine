class TransactionImporter
  ImportResult = Struct.new(:imported, :skipped, :errors, keyword_init: true)

  def initialize(wallet)
    @wallet = wallet
  end

  def import(rows)
    result = ImportResult.new(imported: 0, skipped: 0, errors: [])

    ActiveRecord::Base.transaction do
      rows.each do |row|
        import_row(row, result)
      end
    end

    result
  rescue ActiveRecord::RecordInvalid => e
    result.errors << e.message
    result
  end

  private

  def import_row(row, result)
    asset = Asset.find_or_create_by!(symbol: row[:symbol].upcase)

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
      result.errors << "Row #{row}: #{tx.errors.full_messages.join(', ')}"
      result.skipped += 1
    end
  rescue ActiveRecord::RecordNotUnique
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
