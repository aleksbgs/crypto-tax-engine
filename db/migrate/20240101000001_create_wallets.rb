class CreateWallets < ActiveRecord::Migration[7.1]
  def change
    create_table :wallets do |t|
      t.string :name, null: false
      t.string :exchange
      t.string :address
      t.string :currency, default: "USD"
      t.timestamps
    end
  end
end
