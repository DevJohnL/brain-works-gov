
CREATE SCHEMA IF NOT EXISTS bronze;

CREATE TABLE IF NOT EXISTS bronze.ingestion_log (
    id BIGSERIAL PRIMARY KEY,
    endpoint TEXT NOT NULL,
    batch_id UUID NOT NULL,
    extracted_at TIMESTAMPTZ NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    finished_at TIMESTAMPTZ,
    rows_ingested INTEGER,
    status TEXT NOT NULL,
    error_message TEXT
);

CREATE INDEX IF NOT EXISTS ix_ingestion_log_endpoint_started_at
    ON bronze.ingestion_log (endpoint, started_at DESC);

DO $$
DECLARE
    raw_tables TEXT[] := ARRAY[
        'projeto_investimento',
        'execucao_fisica',
        'empenho',
        'contrato',
        'geometria',
        'historico_situacao_cancelada_paralisada',
        'estudo_viabilidade',
        'data_atualizacao'
    ];
    t TEXT;
BEGIN
    FOREACH t IN ARRAY raw_tables LOOP
        EXECUTE format(
            'CREATE TABLE IF NOT EXISTS bronze.%I (
                id BIGSERIAL PRIMARY KEY,
                batch_id UUID NOT NULL,
                extracted_at TIMESTAMPTZ NOT NULL,
                raw_payload JSONB NOT NULL
            )', t
        );
        EXECUTE format(
            'CREATE INDEX IF NOT EXISTS %I ON bronze.%I USING GIN (raw_payload)',
            'ix_' || t || '_raw_payload_gin', t
        );
        EXECUTE format(
            'CREATE INDEX IF NOT EXISTS %I ON bronze.%I (extracted_at)',
            'ix_' || t || '_extracted_at', t
        );
    END LOOP;
END $$;
