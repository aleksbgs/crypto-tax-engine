# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2024_01_01_000005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "assets", force: :cascade do |t|
    t.string "coingecko_id"
    t.datetime "created_at", null: false
    t.string "name"
    t.string "symbol", null: false
    t.datetime "updated_at", null: false
    t.index ["symbol"], name: "index_assets_on_symbol", unique: true
  end

  create_table "tax_lots", force: :cascade do |t|
    t.datetime "acquired_at", null: false
    t.decimal "amount", precision: 36, scale: 18, null: false
    t.bigint "asset_id", null: false
    t.decimal "cost_basis", precision: 36, scale: 18, null: false
    t.datetime "created_at", null: false
    t.datetime "disposed_at"
    t.decimal "gain", precision: 36, scale: 18
    t.datetime "superseded_at"
    t.bigint "transaction_id", null: false
    t.datetime "updated_at", null: false
    t.index ["acquired_at"], name: "index_tax_lots_on_acquired_at"
    t.index ["asset_id", "disposed_at"], name: "index_tax_lots_on_asset_id_and_disposed_at"
    t.index ["asset_id", "superseded_at"], name: "index_tax_lots_on_asset_id_and_superseded_at"
    t.index ["asset_id"], name: "index_tax_lots_on_asset_id"
    t.index ["disposed_at"], name: "index_tax_lots_on_disposed_at"
    t.index ["transaction_id"], name: "index_tax_lots_on_transaction_id"
  end

  create_table "transactions", force: :cascade do |t|
    t.decimal "amount", precision: 36, scale: 18, null: false
    t.bigint "asset_id", null: false
    t.datetime "created_at", null: false
    t.string "exchange"
    t.decimal "fee", precision: 36, scale: 18, default: "0.0"
    t.decimal "price", precision: 36, scale: 18, null: false
    t.datetime "timestamp", null: false
    t.string "tx_hash"
    t.string "type", null: false
    t.datetime "updated_at", null: false
    t.bigint "wallet_id", null: false
    t.index ["asset_id"], name: "index_transactions_on_asset_id"
    t.index ["timestamp"], name: "index_transactions_on_timestamp"
    t.index ["tx_hash"], name: "index_transactions_on_tx_hash"
    t.index ["wallet_id", "asset_id"], name: "index_transactions_on_wallet_id_and_asset_id"
    t.index ["wallet_id"], name: "index_transactions_on_wallet_id"
  end

  create_table "wallets", force: :cascade do |t|
    t.string "address"
    t.datetime "created_at", null: false
    t.string "currency", default: "USD"
    t.string "exchange"
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "tax_lots", "assets"
  add_foreign_key "tax_lots", "transactions"
  add_foreign_key "transactions", "assets"
  add_foreign_key "transactions", "wallets"
end
