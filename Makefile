.PHONY: up down restart build logs ps ingest bronze-schema silver dbt-deps dbt-run dbt-test dbt-snapshot dbt-docs metabase-provision seed-dump psql clean

COMPOSE = docker compose

up:
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down

restart: down up

build:
	$(COMPOSE) build

logs:
	$(COMPOSE) logs -f

ps:
	$(COMPOSE) ps

ingest:
	$(COMPOSE) run --rm airflow-scheduler python -m ingestion

bronze-schema:
	$(COMPOSE) exec -T postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} < sql/bronze/001_create_schema.sql

silver:
	$(COMPOSE) exec -T postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} < sql/silver/001_create_schema.sql
	$(COMPOSE) exec -T postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} < sql/silver/002_transform_load.sql

dbt-deps:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd /opt/airflow/repo/dbt/brain_works_gov && dbt deps"

dbt-run:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd /opt/airflow/repo/dbt/brain_works_gov && dbt run"

dbt-test:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd /opt/airflow/repo/dbt/brain_works_gov && dbt test"

dbt-snapshot:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd /opt/airflow/repo/dbt/brain_works_gov && dbt snapshot"

dbt-docs:
	$(COMPOSE) run --rm airflow-scheduler bash -c "cd /opt/airflow/repo/dbt/brain_works_gov && dbt docs generate"

metabase-provision:
	python metabase/provision_dashboards.py

seed-dump:
	$(COMPOSE) exec -T postgres pg_dump -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov} -Fc --schema=silver --schema=gold --schema=snapshots -f /tmp/obrasgov_silver_gold.dump
	$(COMPOSE) cp postgres:/tmp/obrasgov_silver_gold.dump ./seed/obrasgov_silver_gold.dump
	$(COMPOSE) exec -T postgres rm -f /tmp/obrasgov_silver_gold.dump

psql:
	$(COMPOSE) exec postgres psql -U $${POSTGRES_USER:-obrasgov} -d $${POSTGRES_DB:-obrasgov}

clean:
	$(COMPOSE) down -v
