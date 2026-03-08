class CreateTaxLots < ActiveRecord::Migration[7.1]
  def change
    create_table :tax_lots do |t|
      t.references :asset, null: false, foreign_key: true
      t.references :transaction, null: false, foreign_key: true
      t.decimal :amount, precision: 36, scale: 18, null: false
      t.decimal :cost_basis, precision: 36, scale: 18, null: false
      t.datetime :acquired_at, null: false
      t.datetime :disposed_at
      t.decimal :gain, precision: 36, scale: 18
      t.timestamps
    end

    add_index :tax_lots, :acquired_at
    add_index :tax_lots, :disposed_at
    add_index :tax_lots, [:asset_id, :disposed_at]
  end
end
