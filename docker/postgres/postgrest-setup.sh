set -eu

export PGPASSWORD="${POSTGRES_PASSWORD}"

psql -h postgres -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" <<SQL
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'web_anon') THEN
        CREATE ROLE web_anon NOLOGIN;
    END IF;
END
\$\$;

GRANT USAGE ON SCHEMA gold TO web_anon;
GRANT SELECT ON ALL TABLES IN SCHEMA gold TO web_anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA gold GRANT SELECT ON TABLES TO web_anon;
GRANT web_anon TO "${POSTGRES_USER}";
SQL

echo "postgrest-setup: role web_anon configurada, SELECT concedido em gold.*."
