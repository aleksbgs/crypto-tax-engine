class CreateTransactions < ActiveRecord::Migration[7.1]
  def change
    create_table :transactions do |t|
      t.references :wallet, null: false, foreign_key: true
      t.references :asset, null: false, foreign_key: true
      t.string :type, null: false               # buy / sell / transfer
      t.decimal :amount, precision: 36, scale: 18, null: false
      t.decimal :price, precision: 36, scale: 18, null: false
      t.decimal :fee, precision: 36, scale: 18, default: 0
      t.datetime :timestamp, null: false
      t.string :exchange
      t.string :tx_hash
      t.timestamps
    end

    add_index :transactions, :timestamp
    add_index :transactions, :tx_hash
    add_index :transactions, [:wallet_id, :asset_id]
  end
end
