import argparse
import logging
import uuid
from datetime import UTC, datetime

from .config import load_settings
from .db import apply_bronze_schema, finish_ingestion_run, get_connection, insert_batch, start_ingestion_run
from .endpoints import ENDPOINTS
from .extractor import iter_pages
from .http_client import ObrasgovClient, RateLimiter

logger = logging.getLogger(__name__)


def run(endpoint_names: list[str], page_size: int | None = None, dry_run: bool = False) -> dict[str, int]:
    settings = load_settings()
    if not dry_run and not settings.postgres_dsn:
        raise SystemExit("POSTGRES_DSN não definido. Configure o .env ou use --dry-run.")

    page_size = page_size or settings.page_size
    client = ObrasgovClient(
        base_url=settings.base_url,
        rate_limiter=RateLimiter(settings.max_requests_per_minute),
        timeout=settings.request_timeout,
    )
    batch_id = str(uuid.uuid4())
    extracted_at = datetime.now(UTC)

    conn = get_connection(settings.postgres_dsn) if not dry_run else None
    if conn is not None:
        apply_bronze_schema(conn)

    totals: dict[str, int] = {}
    failures: dict[str, str] = {}
    try:
        for name in endpoint_names:
            spec = ENDPOINTS[name]
            started_at = datetime.now(UTC)
            log_id = (
                start_ingestion_run(conn, name, batch_id, extracted_at, started_at)
                if conn is not None
                else None
            )

            total = 0
            try:
                for page_records in iter_pages(client, spec, page_size):
                    total += len(page_records)
                    if conn is not None:
                        insert_batch(conn, spec.table, batch_id, extracted_at, page_records)
            except Exception as exc:  # noqa: BLE001 - queremos seguir para os próximos endpoints
                failures[name] = str(exc)
                if conn is not None and log_id is not None:
                    finish_ingestion_run(conn, log_id, datetime.now(UTC), total, "failed", str(exc))
                logger.exception("Falha ao ingerir endpoint %s após %d registros", name, total)
                continue

            totals[name] = total
            if conn is not None and log_id is not None:
                finish_ingestion_run(conn, log_id, datetime.now(UTC), total, "success")
            logger.info(
                "Endpoint %s: %d registros extraídos (batch_id=%s, dry_run=%s)",
                name,
                total,
                batch_id,
                dry_run,
            )
    finally:
        if conn is not None:
            conn.close()

    if failures:
        raise RuntimeError(f"Falha ao ingerir os endpoints: {failures}")

    return totals


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    parser = argparse.ArgumentParser(description="Ingestão ELT dos dados abertos do Obrasgov.br")
    parser.add_argument(
        "--endpoints",
        nargs="+",
        choices=sorted(ENDPOINTS),
        default=sorted(ENDPOINTS),
        help="Endpoints a ingerir (default: todos)",
    )
    parser.add_argument("--page-size", type=int, default=None, help="Tamanho de página (máx. 200)")
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Extrai da API sem gravar no Postgres, apenas loga as contagens por endpoint",
    )
    args = parser.parse_args()
    run(args.endpoints, page_size=args.page_size, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
