.PHONY: up down restart build logs ps ingest bronze-schema silver dbt-deps dbt-run dbt-test dbt-snapshot dbt-docs metabase-provision psql clean

COMPOSE = docker compose

## Sobe toda a infraestrutura (Postgres, Airflow, Metabase) em background
up:
	$(COMPOSE) up -d --build

## Derruba os containers, mantendo os volumes (dados persistem)
down:
	$(COMPOSE) down

restart: down up

## (Re)constrói as imagens sem subir os containers
build:
	$(COMPOSE) build

logs:
	$(COMPOSE) logs -f

ps:
	$(COMPOSE) ps

## Executa a ingestão Bronze manualmente (fora do agendamento do Airflow)
ingest:
	$(COMPOSE) run --rm airflow-scheduler python -m ingestion

## Aplica o schema da Bronze isoladamente (idempotente)
bronze-schema:
	$(COMPOSE) exec -T postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} < sql/bronze/001_create_schema.sql

## Aplica o schema + carga da Silver (Bronze -> Silver)
silver:
	$(COMPOSE) exec -T postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} < sql/silver/001_create_schema.sql
	$(COMPOSE) exec -T postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} < sql/silver/002_transform_load.sql

dbt-deps:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd dbt/brain_works_gov && dbt deps"

## Roda os models da camada Gold (Silver -> Gold)
dbt-run:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd dbt/brain_works_gov && dbt run"

## Roda a bateria de testes de qualidade (unique/not_null/relationships/accepted_values)
dbt-test:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd dbt/brain_works_gov && dbt test"

## Captura o histórico SCD2 de mudanças de situação do projeto
dbt-snapshot:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd dbt/brain_works_gov && dbt snapshot"

## Gera a documentação navegável do dbt (dbt docs generate)
dbt-docs:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd dbt/brain_works_gov && dbt docs generate"

## Cria (idempotente) a conexão, o mapa do Brasil e o dashboard no Metabase
metabase-provision:
	python metabase/provision_dashboards.py

## Abre um psql interativo no Data Warehouse
psql:
	$(COMPOSE) exec postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov}

## Derruba os containers e apaga os volumes (perde todos os dados)
clean:
	$(COMPOSE) down -v
