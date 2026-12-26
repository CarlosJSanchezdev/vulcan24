GO ?= $$(go env GOPATH)/bin/go
ifneq (,$(wildcard $HOME/.go-go1.27.2/bin/go))
  GO := $HOME/.go-go1.27.2/bin/go
endif

COMPOSE ?= docker compose -f ../docker-compose.yml
DB      ?= roadassist

.PHONY: help build run test fmt vet lint tidy migrate seed

help:
	@echo "build   — compila el binario (bin/api)"
	@echo "run     — arranca el servidor local (usa backend/.env si existe, o vars del host)"
	@echo "test    — go test ./..."
	@echo "fmt     — gofmt -w"
	@echo "vet     — go vet"
	@echo "lint    — fmt + vet + build"
	@echo "migrate — aplica migrations/*.up.sql en el Postgres de docker compose"
	@echo "seed    — datos demo (DatabaseSeeder+ServiceSeeder) + tarifas"

build:
	$(GO) build -o bin/api ./cmd/api

run:
	$(GO) run ./cmd/api

test:
	$(GO) test ./...

fmt:
	$(GO) fmt ./...

vet:
	$(GO) vet ./...

lint: fmt vet
	$(GO) build ./...

tidy:
	$(GO) mod tidy

migrate:
	@for f in migrations/*.up.sql; do \
		echo "→ $$f"; \
		$(COMPOSE) exec -T postgres psql -q -U postgres -d $(DB) -v ON_ERROR_STOP=1 < $$f || exit 1; \
	done

seed:
	$(COMPOSE) exec -T postgres psql -q -U postgres -d $(DB) -v ON_ERROR_STOP=1 < migrations/seeds/seed_data.up.sql
	$(COMPOSE) exec -T postgres psql -q -U postgres -d $(DB) -v ON_ERROR_STOP=1 < migrations/seeds/seed_rates.up.sql
