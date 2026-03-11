# Crypto Tax Engine — Functional Specification

## Overview

Crypto Tax Engine is a Rails 8 API-only backend that tracks cryptocurrency transactions and calculates capital gains tax. It supports multiple exchanges, FIFO/LIFO/HIFO cost basis methods, and produces short-term vs long-term gain reports per asset per year.

---

## Core Concepts

### Wallet
A wallet represents an account on a specific exchange (e.g. a Binance account). All transactions are associated with a wallet. A single user may have multiple wallets across different exchanges.

**Supported exchanges:** `binance`, `coinbase`, `kraken`, `gemini`, `manual`

### Asset
A crypto asset identified by its ticker symbol (e.g. `BTC`, `ETH`). Assets are global — not wallet-specific. When a transaction references a symbol that doesn't yet exist, the asset record is created automatically.

### Transaction
A single on-chain or exchange event. Three types are supported:

| Type | Description |
|---|---|
| `buy` | Acquisition of an asset. Opens a new tax lot. |
| `sell` | Disposal of an asset. Closes one or more existing tax lots. |
| `transfer` | Movement of assets between wallets. Ignored by the cost basis calculator. |

Each transaction records: `amount`, `price` (per unit, in USD), `fee`, `timestamp`, `exchange`, and an optional `tx_hash` for deduplication.

### Tax Lot
A tax lot represents a discrete unit of acquisition cost. It is opened when a `buy` transaction is processed and closed when the corresponding asset is sold.

Key fields:
- `amount` — quantity of the asset in this lot
- `cost_basis` — total acquisition cost including fees (`amount × price + fee`)
- `acquired_at` — timestamp of the buy transaction
- `disposed_at` — timestamp of the sell (null if still open)
- `gain` — realized gain or loss at disposal (null if still open)

A lot can be **partially disposed** — the original lot is shrunk and a new closed lot is created for the disposed portion.

---

## Cost Basis Methods

The method is configured via the `COST_BASIS_METHOD` environment variable (default: `fifo`).

### FIFO — First In, First Out
Oldest lots are sold first. Maximizes long-term gain eligibility. Default method.

**Example:** 2 lots open — bought at $20k (30 days ago) and $30k (10 days ago). On sell, the $20k lot is used first.

### LIFO — Last In, First Out
Most recently acquired lots are sold first. Can minimize gains in rising markets.

**Example:** Same 2 lots. On sell, the $30k lot is used first.

### HIFO — Highest In, First Out
Lot with the highest cost basis is sold first. Minimizes realized gain (or maximizes realized loss) at the time of disposal.

**Example:** Same 2 lots. On sell, the $30k lot is used first regardless of acquisition date.

---

## Gain Classification

| Condition | Classification |
|---|---|
| `disposed_at - acquired_at > 365 days` | Long-term capital gain |
| `disposed_at - acquired_at ≤ 365 days` | Short-term capital gain |

Both gains and losses are tracked. A negative `gain` value indicates a capital loss.

---

## Reconciliation

Reconciliation is the process of recalculating all tax lots for a wallet from scratch. It is triggered via `POST /api/v1/wallets/:id/reconcile`.

The process:
1. Finds all assets associated with the wallet's transactions
2. Deletes all existing `TaxLot` records for those assets
3. Groups transactions by asset, orders them by timestamp
4. Runs `CostBasisCalculator` per asset group using the configured method

Reconciliation is **idempotent** — running it multiple times produces the same result. It is executed as a background Sidekiq job with automatic retry (up to 3 attempts, polynomial backoff).

---

## CSV Import

Transactions can be bulk-imported from exchange CSV exports. The importer detects the exchange from the wallet's `exchange` field and delegates to the appropriate parser.

### Supported formats

**Binance** (`POST /api/v1/wallets/:id/import`, wallet must have `exchange: "binance"`)
- Export from: Account > Order History > Export
- Parses columns: `Date(UTC)`, `Pair`, `Side`, `Price`, `Executed`, `Amount`, `Fee`
- `Executed` column (e.g. `"0.5 BTC"`) is parsed to extract amount and symbol

**Coinbase** (`POST /api/v1/wallets/:id/import`, wallet must have `exchange: "coinbase"`)
- Export from: Assets > Generate Report > Transactions
- Handles multi-line CSV header (skips preamble lines before `Timestamp`)
- Maps Coinbase transaction types: `Convert` → `sell`, `Rewards Income` → `buy`

### Deduplication
Transactions with the same `tx_hash` and `exchange` are silently skipped. This allows safe re-importing of the same CSV file without creating duplicates.

### Import result
```json
{
  "imported": 42,
  "skipped": 3,
  "errors": []
}
```

---

## API Reference

Base path: `/api/v1`

All requests and responses use JSON (`Content-Type: application/json`), except CSV import which uses `multipart/form-data`.

### Wallets

| Method | Path | Description |
|---|---|---|
| `GET` | `/wallets` | List all wallets |
| `POST` | `/wallets` | Create a wallet |
| `GET` | `/wallets/:id` | Show a wallet |
| `PATCH` | `/wallets/:id` | Update a wallet |
| `DELETE` | `/wallets/:id` | Delete a wallet and all its transactions |
| `POST` | `/wallets/:id/reconcile` | Queue reconciliation job |
| `POST` | `/wallets/:id/import` | Import CSV file |

**Create/Update wallet body:**
```json
{
  "wallet": {
    "name": "My Binance",
    "exchange": "binance",
    "address": "bnb1abc...",
    "currency": "USD"
  }
}
```

### Transactions

| Method | Path | Description |
|---|---|---|
| `GET` | `/wallets/:wallet_id/transactions` | List transactions for a wallet (ordered by timestamp) |
| `POST` | `/wallets/:wallet_id/transactions` | Create a single transaction |

**Create transaction body:**
```json
{
  "transaction": {
    "symbol": "BTC",
    "type": "buy",
    "amount": "1.5",
    "price": "30000.00",
    "fee": "15.00",
    "timestamp": "2025-01-15T10:00:00Z",
    "exchange": "binance",
    "tx_hash": "abc123"
  }
}
```

### Assets

| Method | Path | Description |
|---|---|---|
| `GET` | `/assets` | List all assets |
| `GET` | `/assets/:id` | Show an asset |
| `GET` | `/assets/:id/gains` | Capital gains report for an asset |
| `GET` | `/assets/:id/gains?year=2025` | Gains filtered to a specific tax year |

**Gains response:**
```json
{
  "asset": "BTC",
  "year": 2025,
  "total_gain": "15000.0",
  "short_term_gain": "5000.0",
  "long_term_gain": "10000.0",
  "lots_count": 3
}
```

### Tax Lots

| Method | Path | Description |
|---|---|---|
| `GET` | `/tax_lots` | List all tax lots |
| `GET` | `/tax_lots?status=open` | Only open (not yet disposed) lots |
| `GET` | `/tax_lots?status=closed` | Only closed (disposed) lots |
| `GET` | `/tax_lots?asset_id=1` | Lots for a specific asset |
| `GET` | `/tax_lots?status=closed&asset_id=1` | Filters can be combined |
| `GET` | `/tax_lots/:id` | Show a single tax lot |

---

## Error Handling

| HTTP Status | Meaning |
|---|---|
| `200 OK` | Success |
| `201 Created` | Resource created |
| `204 No Content` | Deleted successfully |
| `400 Bad Request` | Missing required parameter (e.g. no CSV file) |
| `404 Not Found` | Record does not exist |
| `422 Unprocessable Entity` | Validation failed; body contains `{ "errors": [...] }` |

---

## Environment Variables

| Variable | Default | Description |
|---|---|---|
| `COST_BASIS_METHOD` | `fifo` | Cost basis method: `fifo`, `lifo`, or `hifo` |
| `DATABASE_URL` | — | PostgreSQL connection string |
| `REDIS_URL` | — | Redis connection string (for Sidekiq) |
| `RAILS_ENV` | `development` | Rails environment |

---

## Data Model

```
wallets
  id, name, exchange, address, currency

transactions
  id, wallet_id, asset_id
  type (buy/sell/transfer)
  amount, price, fee          -- BigDecimal (precision 36, scale 18)
  timestamp, exchange, tx_hash

assets
  id, symbol (unique), name, coingecko_id

tax_lots
  id, asset_id, transaction_id
  amount, cost_basis, gain    -- BigDecimal (precision 36, scale 18)
  acquired_at, disposed_at
```

Foreign keys: `transactions → wallets`, `transactions → assets`, `tax_lots → assets`, `tax_lots → transactions`

---

## Precision

All monetary and quantity values use `BigDecimal` with precision 36 and scale 18. This handles both very small amounts (e.g. fractions of Satoshi) and very large values without floating-point rounding errors.
