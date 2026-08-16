# İlk kurulum: cp infra/.env.example infra/.env
COMPOSE := docker compose -f infra/docker-compose.yml --env-file infra/.env

-include infra/.env
export

.PHONY: up down db-shell

up:
	$(COMPOSE) up -d

down:
	$(COMPOSE) down

db-shell:
	$(COMPOSE) exec db psql -U $(POSTGRES_USER) -d $(POSTGRES_DB)
