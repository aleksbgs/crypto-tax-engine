.PHONY: help build up down restart logs shell db-shell \
        setup db-create db-migrate db-rollback db-reset db-seed \
        test lint console routes sidekiq-ui

# Default target
help:
	@echo ""
	@echo "Usage: make <target>"
	@echo ""
	@echo "  Docker"
	@echo "    build        Build Docker images"
	@echo "    up           Start all services"
	@echo "    down         Stop all services"
	@echo "    restart      Restart all services"
	@echo "    logs         Tail logs (use svc=web|sidekiq|db|redis)"
	@echo "    shell        Open a bash shell in the web container"
	@echo "    db-shell     Open psql in the db container"
	@echo ""
	@echo "  Setup"
	@echo "    setup        Full first-time setup (build + db create + migrate)"
	@echo "    install      Bundle install inside container"
	@echo ""
	@echo "  Database"
	@echo "    db-create    Create databases"
	@echo "    db-migrate   Run pending migrations"
	@echo "    db-rollback  Rollback last migration"
	@echo "    db-reset     Drop, create and migrate"
	@echo "    db-seed      Run db/seeds.rb"
	@echo ""
	@echo "  Development"
	@echo "    test         Run RSpec test suite"
	@echo "    lint         Run RuboCop"
	@echo "    console      Open Rails console"
	@echo "    routes       Print all routes"
	@echo ""

# ── Docker ────────────────────────────────────────────────────────────────────

build:
	docker compose build

up:
	docker compose up -d

down:
	docker compose down

restart:
	docker compose restart

logs:
	docker compose logs -f $(svc)

shell:
	docker compose exec web bash

db-shell:
	docker compose exec db psql -U $${POSTGRES_USER} -d $${POSTGRES_DB}

# ── Setup ─────────────────────────────────────────────────────────────────────

setup: build up db-create db-migrate
	@echo "Setup complete."

install:
	docker compose run --rm web bundle install

# ── Database ──────────────────────────────────────────────────────────────────

db-create:
	docker compose run --rm web rails db:create

db-migrate:
	docker compose run --rm web rails db:migrate

db-rollback:
	docker compose run --rm web rails db:rollback

db-reset:
	docker compose run --rm web rails db:drop db:create db:migrate

db-seed:
	docker compose run --rm web rails db:seed

# ── Development ───────────────────────────────────────────────────────────────

db-test-prepare:
	docker compose run --rm \
		-e RAILS_ENV=test \
		-e DATABASE_URL=postgres://postgres:password@db:5432/crypto_tax_engine_test \
		web rails db:create db:migrate

test: db-test-prepare
	docker compose run --rm \
		-e RAILS_ENV=test \
		-e DATABASE_URL=postgres://postgres:password@db:5432/crypto_tax_engine_test \
		web bundle exec rspec

lint:
	docker compose run --rm web bundle exec rubocop

console:
	docker compose run --rm -it web rails console

routes:
	docker compose run --rm web rails routes
