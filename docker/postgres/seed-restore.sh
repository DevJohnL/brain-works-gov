set -eu

export PGPASSWORD="${POSTGRES_PASSWORD}"

existing_rows=$(psql -h postgres -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" -tAc \
  "select count(*) from information_schema.tables where table_schema = 'gold' and table_name = 'dim_projeto'")

if [ "${existing_rows}" != "0" ]; then
  row_count=$(psql -h postgres -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" -tAc "select count(*) from gold.dim_projeto")
  if [ "${row_count}" != "0" ]; then
    echo "db-seed: gold.dim_projeto já tem ${row_count} linhas, pulando restauração."
    exit 0
  fi
fi

echo "db-seed: restaurando seed/obrasgov_silver_gold.dump (Silver + Gold + Snapshots)..."
pg_restore -h postgres -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" --no-owner --no-privileges --clean --if-exists /seed/obrasgov_silver_gold.dump
echo "db-seed: restauração concluída."
