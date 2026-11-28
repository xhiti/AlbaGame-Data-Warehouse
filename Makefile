# Convenience wrapper around docker compose. Every target also works as a plain
# command (see README), so make is optional - handy on Windows.

COMPOSE := docker compose
SQL     := $(COMPOSE) exec -T mssql bash /workspace/scripts/sql.sh

.DEFAULT_GOAL := help
.PHONY: help up build test etl lint shell down clean

help: ## Show this help
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-7s %s\n", $$1, $$2}'

.env:
	cp .env.example .env

up: .env ## Start SQL Server and wait until it accepts connections
	$(COMPOSE) up -d
	$(SQL) wait

build: ## Create both databases, load the warehouse, build aggregates, run checks
	$(SQL) build

test: ## Run the assertion scripts and smoke-run the sample queries
	$(SQL) test

etl: ## Run the ETL again (incremental)
	$(SQL) etl

lint: ## Lint all T-SQL (needs Node.js)
	npx --yes tsqllint@1.15.3 -c .tsqllintrc sql tests

shell: ## Open an interactive sqlcmd session on the warehouse
	$(COMPOSE) exec mssql bash /workspace/scripts/sql.sh shell

down: ## Stop SQL Server, keep its data volume
	$(COMPOSE) down

clean: ## Stop SQL Server and delete its data volume
	$(COMPOSE) down --volumes
