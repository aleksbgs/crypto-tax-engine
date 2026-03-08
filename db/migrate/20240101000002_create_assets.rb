class CreateAssets < ActiveRecord::Migration[7.1]
  def change
    create_table :assets do |t|
      t.string :symbol, null: false
      t.string :name
      t.string :coingecko_id
      t.timestamps
    end

    add_index :assets, :symbol, unique: true
  end
end
