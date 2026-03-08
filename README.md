# Crypto Tax Engine

A Rails API backend for tracking crypto transactions and calculating capital gains taxes

## Features

- Import transactions from Binance and Coinbase CSV exports
- FIFO / LIFO / HIFO cost basis calculation
- Short-term vs long-term capital gain classification
- Background reconciliation via Sidekiq
- PostgreSQL persistence with full audit trail
- 110 RSpec tests (models, services, jobs, requests)

---

## Architecture

```
crypto-tax-engine/
├── app/
│   ├── models/
│   │   ├── transaction.rb       # buy / sell / transfer
│   │   ├── wallet.rb            # exchange account
│   │   ├── asset.rb             # BTC, ETH, etc.
│   │   └── tax_lot.rb           # FIFO/LIFO/HIFO lot tracking
│   ├── services/
│   │   ├── transaction_importer.rb    # generic row importer
│   │   ├── cost_basis_calculator.rb   # opens/closes tax lots
│   │   └── gain_calculator.rb         # short/long-term report
│   ├── jobs/
│   │   └── reconcile_transactions_job.rb  # Sidekiq background job
│   └── controllers/api/v1/
│       ├── wallets_controller.rb
│       ├── transactions_controller.rb
│       ├── assets_controller.rb
│       └── tax_lots_controller.rb
├── lib/exchanges/
│   ├── binance_importer.rb      # Binance CSV parser
│   └── coinbase_importer.rb     # Coinbase CSV parser
├── db/migrate/                  # 4 migrations
├── spec/                        # 110 RSpec examples
├── .env                         # local secrets (git-ignored)
├── .env.example                 # template for new devs
├── Dockerfile
├── docker-compose.yml
└── Makefile
```

---

## Quick Start

### Prerequisites

- Docker + Docker Compose
- Make

### First-time setup

```bash
git clone https://github.com/yourname/crypto-tax-engine
cd crypto-tax-engine

cp .env.example .env   # edit credentials if needed
make setup             # build + start + db:create + db:migrate
```

`make setup` runs: **build → up → db:create → db:migrate**

The API is now available at `http://localhost:3000`.

---

## Makefile Commands

```bash
# Docker
make build          # Build Docker images
make up             # Start all services (detached)
make down           # Stop all services
make restart        # Restart all services
make logs svc=web   # Tail logs for a specific service
make shell          # bash inside web container
make db-shell       # psql inside db container

# Setup
make setup          # Full first-time setup
make install        # Bundle install inside container

# Database
make db-create      # Create databases
make db-migrate     # Run pending migrations
make db-rollback    # Rollback last migration
make db-reset       # Drop → create → migrate
make db-seed        # Run db/seeds.rb

# Development
make test           # Run RSpec test suite (110 examples)
make lint           # Run RuboCop
make console        # Rails console
make routes         # Print all routes
```

---

## API Routes

Base URL: `http://localhost:3000/api/v1`

### Wallets

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/wallets` | List all wallets |
| `POST` | `/wallets` | Create a wallet |
| `GET` | `/wallets/:id` | Get a wallet |
| `PATCH` | `/wallets/:id` | Update a wallet |
| `DELETE` | `/wallets/:id` | Delete a wallet |
| `POST` | `/wallets/:id/reconcile` | Queue reconciliation job |
| `POST` | `/wallets/:id/import` | Import CSV file |

### Transactions

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/wallets/:wallet_id/transactions` | List transactions |
| `POST` | `/wallets/:wallet_id/transactions` | Add a transaction |

### Assets

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/assets` | List all assets |
| `GET` | `/assets/:id` | Get an asset |
| `GET` | `/assets/:id/gains` | Capital gain report |
| `GET` | `/assets/:id/gains?year=2024` | Gain report filtered by year |

### Tax Lots

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/tax_lots` | List all tax lots |
| `GET` | `/tax_lots?status=open` | Open (undisposed) lots |
| `GET` | `/tax_lots?status=closed` | Closed (disposed) lots |
| `GET` | `/tax_lots?asset_id=1` | Lots for a specific asset |
| `GET` | `/tax_lots/:id` | Get a tax lot |

---

## Manual API Testing (curl)

### 1. Create a wallet

```bash
curl -s -X POST http://localhost:3000/api/v1/wallets \
  -H "Content-Type: application/json" \
  -d '{"wallet": {"name": "My Binance", "exchange": "binance"}}'
```

```json
{"id":1,"name":"My Binance","exchange":"binance","currency":"USD",...}
```

### 2. Add transactions

```bash
# Buy 0.5 BTC at $60,000
curl -s -X POST http://localhost:3000/api/v1/wallets/1/transactions \
  -H "Content-Type: application/json" \
  -d '{
    "transaction": {
      "symbol": "BTC",
      "type": "buy",
      "amount": "0.5",
      "price": "60000",
      "fee": "10",
      "timestamp": "2024-01-15T10:00:00Z"
    }
  }'
```

```bash
# Sell 0.3 BTC at $75,000
curl -s -X POST http://localhost:3000/api/v1/wallets/1/transactions \
  -H "Content-Type: application/json" \
  -d '{
    "transaction": {
      "symbol": "BTC",
      "type": "sell",
      "amount": "0.3",
      "price": "75000",
      "fee": "5",
      "timestamp": "2024-06-01T10:00:00Z"
    }
  }'
```

### 3. Trigger reconciliation (calculates tax lots)

```bash
curl -s -X POST http://localhost:3000/api/v1/wallets/1/reconcile
```

```json
{"message":"Reconciliation queued for wallet 1"}
```

### 4. View tax lots

```bash
# All lots
curl -s http://localhost:3000/api/v1/tax_lots | jq

# Only open lots
curl -s "http://localhost:3000/api/v1/tax_lots?status=open" | jq

# Only closed (disposed) lots
curl -s "http://localhost:3000/api/v1/tax_lots?status=closed" | jq
```

### 5. Capital gains report

```bash
# All-time gains for asset id=1
curl -s http://localhost:3000/api/v1/assets/1/gains | jq

# Filtered by year
curl -s "http://localhost:3000/api/v1/assets/1/gains?year=2024" | jq
```

```json
{
  "asset": "BTC",
  "year": 2024,
  "total_gain": "4490.0",
  "short_term_gain": "4490.0",
  "long_term_gain": "0.0",
  "lots_count": 1
}
```

### 6. Import from exchange CSV

```bash
# Binance CSV
curl -s -X POST http://localhost:3000/api/v1/wallets/1/import \
  -F "file=@/path/to/binance_export.csv"

# Coinbase CSV
curl -s -X POST http://localhost:3000/api/v1/wallets/2/import \
  -F "file=@/path/to/coinbase_transactions.csv"
```

---

## Running Tests

```bash
make test
```

Output:

```
110 examples, 0 failures
```

Test suite covers:

| Category | Examples |
|----------|----------|
| Models (Wallet, Asset, Transaction, TaxLot) | 44 |
| Services (CostBasisCalculator, GainCalculator, TransactionImporter) | 32 |
| Jobs (ReconcileTransactionsJob) | 3 |
| Request specs (all API endpoints) | 31 |

To run a specific file or example:

```bash
# Single file
docker compose run --rm \
  -e RAILS_ENV=test \
  -e DATABASE_URL=postgres://postgres:password@db:5432/crypto_tax_engine_test \
  web bundle exec rspec spec/models/wallet_spec.rb

# Single example by line
docker compose run --rm \
  -e RAILS_ENV=test \
  -e DATABASE_URL=postgres://postgres:password@db:5432/crypto_tax_engine_test \
  web bundle exec rspec spec/services/cost_basis_calculator_spec.rb:48
```

---

## Tax Lot Methods

| Method | Description | Best for |
|--------|-------------|----------|
| **FIFO** (default) | First In, First Out | Standard compliance |
| **LIFO** | Last In, First Out | Rising markets (defers gains) |
| **HIFO** | Highest In, First Out | Minimizing taxable gains |

Set via environment variable:

```bash
COST_BASIS_METHOD=hifo
```

---

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `POSTGRES_USER` | `postgres` | PostgreSQL username |
| `POSTGRES_PASSWORD` | — | PostgreSQL password |
| `POSTGRES_DB` | `crypto_tax_engine_development` | Database name |
| `DATABASE_URL` | — | Full PostgreSQL connection string |
| `REDIS_URL` | `redis://redis:6379/0` | Redis URL for Sidekiq |
| `RAILS_ENV` | `development` | Rails environment |
| `RAILS_MAX_THREADS` | `5` | Puma thread pool size |
| `COST_BASIS_METHOD` | `fifo` | Tax lot method: `fifo`, `lifo`, `hifo` |

Copy `.env.example` to `.env` and fill in your values before running.

---

## Supported Exchanges

| Exchange | Import method |
|----------|--------------|
| Binance | CSV — `Exchanges::BinanceImporter` |
| Coinbase | CSV — `Exchanges::CoinbaseImporter` |
| Manual | Direct API `POST /wallets/:id/transactions` |
| Kraken, Gemini | Wallet tracking only (no CSV importer yet) |
