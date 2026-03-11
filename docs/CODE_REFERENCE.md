# Crypto Tax Engine — Code Reference

## Directory Structure

```
app/
  models/
    wallet.rb                        # Exchange account; owns transactions
    asset.rb                         # Crypto symbol; owns tax_lots
    transaction.rb                   # buy/sell/transfer event
    tax_lot.rb                       # Cost basis unit, opened/closed on buy/sell
  services/
    cost_basis_calculator.rb         # FIFO/LIFO/HIFO lot open/close logic
    gain_calculator.rb               # Short/long-term gain report per asset
    transaction_importer.rb          # Generic row-based importer
  controllers/api/v1/
    wallets_controller.rb
    transactions_controller.rb
    assets_controller.rb
    tax_lots_controller.rb
  jobs/
    reconcile_transactions_job.rb    # Sidekiq job; idempotent recalculation

lib/exchanges/
  binance_importer.rb               # Binance CSV parser
  coinbase_importer.rb              # Coinbase CSV parser

db/
  schema.rb                         # 4 tables: wallets, assets, transactions, tax_lots
  migrate/                          # 4 migrations in chronological order

spec/
  models/                           # Model unit tests
  services/                         # Service unit tests
  jobs/                             # Job tests
  requests/api/v1/                  # Integration/request specs
  factories/                        # FactoryBot factories
```

---

## Models

### `Wallet` — [app/models/wallet.rb](../app/models/wallet.rb)

Represents an exchange account. The top-level owner of transactions.

**Associations**
- `has_many :transactions, dependent: :destroy`

**Validations**
- `name` — required
- `exchange` — must be one of `SUPPORTED_EXCHANGES` if present

**Constants**
- `SUPPORTED_EXCHANGES = %w[binance coinbase kraken gemini manual]`

**Methods**

| Method | Returns | Description |
|---|---|---|
| `assets` | `ActiveRecord::Relation<Asset>` | Distinct assets that have transactions in this wallet. Uses a JOIN rather than a direct association. |
| `total_value_usd` | `BigDecimal` | Sum of `amount × price` for all buy transactions. Note: this is cost basis total, not current market value. |

---

### `Asset` — [app/models/asset.rb](../app/models/asset.rb)

Represents a cryptocurrency (e.g. BTC, ETH). Global — not scoped to a wallet.

**Associations**
- `has_many :transactions`
- `has_many :tax_lots`

**Validations**
- `symbol` — required, unique (case-insensitive)

**Callbacks**
- `before_save` — upcases `symbol` (ensures consistent storage)

**Methods**

| Method | Returns | Description |
|---|---|---|
| `open_lots` | `ActiveRecord::Relation<TaxLot>` | Tax lots with `disposed_at: nil`, ordered oldest first. |
| `total_gain` | `BigDecimal` | Sum of `gain` across all closed lots. Includes both gains and losses. |
| `short_term_gain` | `BigDecimal` | Sum of `gain` where `disposed_at - acquired_at ≤ 1 year`. SQL interval comparison. |
| `long_term_gain` | `BigDecimal` | Sum of `gain` where `disposed_at - acquired_at > 1 year`. |

---

### `Transaction` — [app/models/transaction.rb](../app/models/transaction.rb)

A single crypto event (buy, sell, or transfer).

**Important:** `self.inheritance_column = nil` disables Rails STI. The `type` column is a plain domain field.

**Associations**
- `belongs_to :wallet`
- `belongs_to :asset`
- `has_many :tax_lots`

**Validations**
- `type` — must be one of `TYPES = %w[buy sell transfer]`
- `amount`, `price` — numeric, greater than 0
- `fee` — numeric, greater than or equal to 0
- `timestamp` — required
- `tx_hash` — unique scoped to `exchange` (allows same hash on different exchanges)

**Scopes**

| Scope | SQL |
|---|---|
| `buys` | `WHERE type = 'buy'` |
| `sells` | `WHERE type = 'sell'` |
| `transfers` | `WHERE type = 'transfer'` |
| `ordered` | `ORDER BY timestamp ASC` |

**Methods**

| Method | Returns | Description |
|---|---|---|
| `total_cost` | `BigDecimal` | `(amount × price) + fee` — used as cost basis when opening a lot |
| `proceeds` | `BigDecimal` | `amount × price` — used as gross proceeds when closing lots (fee not deducted here) |

---

### `TaxLot` — [app/models/tax_lot.rb](../app/models/tax_lot.rb)

A unit of acquisition cost. Created on buy, updated/closed on sell.

**Associations**
- `belongs_to :asset`
- `belongs_to :source_transaction, class_name: "Transaction", foreign_key: :transaction_id`

**Validations**
- `amount`, `cost_basis`, `acquired_at` — required
- `amount` — greater than 0
- `cost_basis` — greater than or equal to 0

**Scopes**

| Scope | SQL |
|---|---|
| `open` | `WHERE disposed_at IS NULL` |
| `closed` | `WHERE disposed_at IS NOT NULL` |
| `fifo` | `ORDER BY acquired_at ASC` |
| `lifo` | `ORDER BY acquired_at DESC` |
| `hifo` | `ORDER BY cost_basis DESC` |

**Methods**

| Method | Returns | Description |
|---|---|---|
| `long_term?` | `Boolean` | `true` if `(disposed_at - acquired_at) > 365 days`. Returns `false` if not yet disposed. |
| `short_term?` | `Boolean` | Negation of `long_term?` |
| `cost_per_unit` | `BigDecimal` | `cost_basis / amount` |
| `unrealized_gain(current_price)` | `BigDecimal` | `(current_price - cost_per_unit) × amount`. Requires caller to supply market price. |

---

## Services

### `CostBasisCalculator` — [app/services/cost_basis_calculator.rb](../app/services/cost_basis_calculator.rb)

Opens and closes `TaxLot` records based on buy and sell transactions.

**Constructor**
```ruby
CostBasisCalculator.new(transactions, method: :fifo)
```
- `transactions` — array of `Transaction` objects (sorted by timestamp internally)
- `method` — `:fifo`, `:lifo`, or `:hifo` (default: `:fifo`)
- Raises `ArgumentError` for unknown method

**Public methods**

| Method | Returns | Description |
|---|---|---|
| `calculate` | `Array<TaxLot>` | Processes all transactions and persists tax lots to the database. Returns all lots created during this call. |

**Private methods**

| Method | Description |
|---|---|
| `open_lot(tx)` | Creates a new `TaxLot` with `cost_basis = tx.total_cost` and `acquired_at = tx.timestamp`. |
| `close_lots(tx)` | Iterates open lots in the configured order. For each lot, computes `gain = proceeds - realized_cost`. Handles full and partial disposals. |
| `ordered_lots(asset)` | Returns `TaxLot.open.where(asset: asset)` with the appropriate ordering scope applied. |

**Partial lot disposal logic** (`close_lots`)

When a sell covers only part of a lot:
1. The existing lot is **shrunk** (`amount` and `cost_basis` reduced proportionally)
2. A **new closed lot** is created for the disposed portion with `disposed_at` and `gain` set

When a sell spans multiple lots, the loop continues consuming lots until `remaining = 0`.

**Oversell warning:** If a sell exceeds all available lots, a `Rails.logger.warn` is emitted with the oversold amount. No error is raised.

---

### `GainCalculator` — [app/services/gain_calculator.rb](../app/services/gain_calculator.rb)

Produces a gain/loss report for an asset.

**Constructor**
```ruby
GainCalculator.new(asset)
```

**Return type: `GainReport` (Struct)**
```ruby
GainReport = Struct.new(:asset, :total_gain, :short_term_gain, :long_term_gain, :lots, keyword_init: true)
```

**Public methods**

| Method | Signature | Description |
|---|---|---|
| `calculate` | `calculate(year: nil) → GainReport` | Calculates gains for all years, or filtered to a specific year. Uses `TaxLot#short_term?` / `#long_term?` on each lot. |
| `calculate_all_years` | `calculate_all_years → Hash<Integer, GainReport>` | Returns a hash of `{ year => GainReport }` for every year in which a lot was disposed. |

**Year filtering** (`closed_lots` private method): Uses `EXTRACT(year FROM disposed_at)` in SQL, not in-memory filtering.

---

### `TransactionImporter` — [app/services/transaction_importer.rb](../app/services/transaction_importer.rb)

Imports an array of row hashes into `Transaction` records for a given wallet.

**Constructor**
```ruby
TransactionImporter.new(wallet)
```

**Return type: `ImportResult` (Struct)**
```ruby
ImportResult = Struct.new(:imported, :skipped, :errors, keyword_init: true)
```

**Public methods**

| Method | Signature | Description |
|---|---|---|
| `import` | `import(rows) → ImportResult` | Processes each row inside a single database transaction. On `RecordInvalid`, the error is appended and the method returns (partial rollback via the outer transaction). |

**Row format** (hash with symbol keys):
```ruby
{
  symbol:    "BTC",
  type:      "buy",          # normalized via normalize_type
  amount:    BigDecimal,
  price:     BigDecimal,
  fee:       BigDecimal,     # defaults to 0
  timestamp: Time,
  exchange:  "binance",      # defaults to wallet.exchange
  tx_hash:   "abc123"        # optional
}
```

**`normalize_type` mapping:**

| Input | Output |
|---|---|
| `buy`, `bought`, `purchase` | `buy` |
| `sell`, `sold` | `sell` |
| `transfer`, `send`, `receive` | `transfer` |

**Deduplication:** `ActiveRecord::RecordNotUnique` (raised when `tx_hash + exchange` already exists) is rescued per-row and counted as `skipped`. The surrounding transaction is **not** rolled back.

---

## Jobs

### `ReconcileTransactionsJob` — [app/jobs/reconcile_transactions_job.rb](../app/jobs/reconcile_transactions_job.rb)

Sidekiq background job that recalculates all tax lots for a wallet.

**Queue:** `default`

**Retry policy:** `retry_on StandardError, wait: :polynomially_longer, attempts: 3`

**Signature:**
```ruby
perform(wallet_id, method: ENV.fetch("COST_BASIS_METHOD", "fifo"))
```

**Execution steps:**
1. Load the wallet by `wallet_id` (raises `ActiveRecord::RecordNotFound` if missing — triggers retry)
2. Collect all distinct `asset_id` values from the wallet's transactions
3. `TaxLot.where(asset_id: asset_ids).delete_all` — bulk delete without callbacks
4. Group transactions by `asset_id`, order each group by `timestamp`
5. Run `CostBasisCalculator.new(txs, method:).calculate` per group

**Idempotency:** Because all lots are deleted before recalculating, the job can safely be run multiple times.

**Triggered by:** `POST /api/v1/wallets/:id/reconcile` → `ReconcileTransactionsJob.perform_later(wallet.id)`

---

## Exchange Importers

Both importers follow the same interface: `initialize(wallet, file_path)` + `import → ImportResult`.

### `Exchanges::BinanceImporter` — [lib/exchanges/binance_importer.rb](../lib/exchanges/binance_importer.rb)

Parses Binance trade history CSVs (export from Account > Order History > Export).

**CSV column mapping:**

| CSV Column | Internal field |
|---|---|
| `Date(UTC)` | `timestamp` |
| `Side` | `type` (lowercased) |
| `Price` | `price` (commas stripped) |
| `Executed` | `amount` + `symbol` (e.g. `"0.5 BTC"` → `0.5`, `"BTC"`) |
| `Fee` | `fee` (amount portion only) |

**`split_amount(str)`:** Parses strings like `"0.5 BTC"` using regex `\A([\d.]+)\s*([A-Z]+)\z`. Returns `[nil, nil]` on failure.

**Error handling:** Malformed rows raise `ArgumentError` or `TypeError`, which are rescued per-row. A warning is logged and the row is skipped (returns `nil`, filtered by `.compact`).

---

### `Exchanges::CoinbaseImporter` — [lib/exchanges/coinbase_importer.rb](../lib/exchanges/coinbase_importer.rb)

Parses Coinbase transaction history CSVs (export from Assets > Generate Report > Transactions).

**Preamble handling:** Coinbase CSVs include non-CSV lines before the actual data. The parser scans for the first line starting with `"Timestamp"` and parses only from that line onward.

**Transaction type mapping:**

| Coinbase type | Internal type | Notes |
|---|---|---|
| `Buy` | `buy` | |
| `Sell` | `sell` | |
| `Send` | `transfer` | |
| `Receive` | `transfer` | |
| `Convert` | `sell` | Treated as disposal for tax purposes |
| `Rewards Income` | `buy` | Treated as acquisition at market price |

Types not in this map return `nil` and the row is skipped.

**Fields parsed:** `Timestamp`, `Asset` (symbol), `Quantity Transacted`, `Spot Price at Transaction`, `Fees and/or Spread`, `ID` (as `tx_hash`). Non-numeric characters are stripped from price and fee fields.

---

## Database Schema

### `wallets`
| Column | Type | Notes |
|---|---|---|
| `id` | bigint PK | |
| `name` | string | NOT NULL |
| `exchange` | string | |
| `address` | string | |
| `currency` | string | default `"USD"` |

### `assets`
| Column | Type | Notes |
|---|---|---|
| `id` | bigint PK | |
| `symbol` | string | NOT NULL, unique index |
| `name` | string | |
| `coingecko_id` | string | |

### `transactions`
| Column | Type | Notes |
|---|---|---|
| `id` | bigint PK | |
| `wallet_id` | bigint FK | |
| `asset_id` | bigint FK | |
| `type` | string | NOT NULL; `buy`/`sell`/`transfer` |
| `amount` | decimal(36,18) | NOT NULL |
| `price` | decimal(36,18) | NOT NULL |
| `fee` | decimal(36,18) | default `0.0` |
| `timestamp` | datetime | NOT NULL |
| `exchange` | string | |
| `tx_hash` | string | unique index |

**Indexes:** `(wallet_id, asset_id)`, `timestamp`, `tx_hash`, `wallet_id`, `asset_id`

### `tax_lots`
| Column | Type | Notes |
|---|---|---|
| `id` | bigint PK | |
| `asset_id` | bigint FK | |
| `transaction_id` | bigint FK | |
| `amount` | decimal(36,18) | NOT NULL |
| `cost_basis` | decimal(36,18) | NOT NULL |
| `gain` | decimal(36,18) | null until disposed |
| `acquired_at` | datetime | NOT NULL |
| `disposed_at` | datetime | null = open lot |

**Indexes:** `(asset_id, disposed_at)`, `acquired_at`, `disposed_at`, `transaction_id`, `asset_id`

---

## Key Design Decisions

**No STI on Transaction:** `self.inheritance_column = nil` — `type` is a plain enum-like string column. Rails STI was explicitly disabled to avoid subclass-per-type complexity.

**BigDecimal everywhere:** All financial and quantity columns use `decimal(36, 18)`. This handles values from fractions of a Satoshi up to large portfolio totals without floating-point errors.

**Idempotent reconciliation:** `ReconcileTransactionsJob` always deletes and recalculates. This simplifies correctness — no need to track incremental changes or handle amendment logic.

**Partial lot splitting:** When a sell partially consumes a lot, the original lot record is mutated (amount/cost_basis reduced) and a new closed lot is inserted for the disposed portion. This preserves the original `acquired_at` on the remaining open lot.

**Deduplication scope:** `tx_hash` uniqueness is scoped to `exchange`. The same hash can appear on different exchanges (unlikely but architecturally safe).

**Asset auto-creation:** `TransactionImporter` calls `Asset.find_or_create_by!(symbol:)` per row. Assets are never pre-seeded — they emerge from transaction imports.
