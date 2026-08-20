import json
import logging
from collections.abc import Iterable
from datetime import datetime
from pathlib import Path
from typing import Any

import psycopg2
import psycopg2.extras

logger = logging.getLogger(__name__)

_BRONZE_SCHEMA_SQL = Path(__file__).resolve().parent.parent / "sql" / "bronze" / "001_create_schema.sql"


def get_connection(dsn: str):
    return psycopg2.connect(dsn)


def apply_bronze_schema(conn) -> None:
    with conn.cursor() as cur:
        cur.execute(_BRONZE_SCHEMA_SQL.read_text(encoding="utf-8"))
    conn.commit()


def start_ingestion_run(conn, endpoint: str, batch_id: str, extracted_at: datetime, started_at: datetime) -> int:
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO bronze.ingestion_log (endpoint, batch_id, extracted_at, started_at, status)
            VALUES (%s, %s, %s, %s, 'running')
            RETURNING id
            """,
            (endpoint, batch_id, extracted_at, started_at),
        )
        log_id = cur.fetchone()[0]
    conn.commit()
    return log_id


def finish_ingestion_run(
    conn,
    log_id: int,
    finished_at: datetime,
    rows_ingested: int,
    status: str,
    error_message: str | None = None,
) -> None:
    with conn.cursor() as cur:
        cur.execute(
            """
            UPDATE bronze.ingestion_log
            SET finished_at = %s, rows_ingested = %s, status = %s, error_message = %s
            WHERE id = %s
            """,
            (finished_at, rows_ingested, status, error_message, log_id),
        )
    conn.commit()


def insert_batch(
    conn,
    table: str,
    batch_id: str,
    extracted_at: datetime,
    records: Iterable[dict[str, Any]],
) -> int:
    rows = [(batch_id, extracted_at, json.dumps(record, ensure_ascii=False)) for record in records]
    if not rows:
        return 0
    with conn.cursor() as cur:
        psycopg2.extras.execute_values(
            cur,
            f"INSERT INTO {table} (batch_id, extracted_at, raw_payload) VALUES %s",
            rows,
            template="(%s, %s, %s::jsonb)",
        )
    conn.commit()
    return len(rows)
