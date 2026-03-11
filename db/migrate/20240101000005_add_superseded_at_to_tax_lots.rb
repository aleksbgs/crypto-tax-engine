class AddSupersededAtToTaxLots < ActiveRecord::Migration[8.1]
  def change
    add_column :tax_lots, :superseded_at, :datetime
    add_index :tax_lots, [:asset_id, :superseded_at]
  end
end
