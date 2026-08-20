import os
from dataclasses import dataclass

from dotenv import load_dotenv

load_dotenv()


@dataclass(frozen=True)
class Settings:
    base_url: str
    page_size: int
    max_requests_per_minute: int
    request_timeout: int
    postgres_dsn: str | None


def load_settings() -> Settings:
    return Settings(
        base_url=os.environ.get(
            "OBRASGOV_BASE_URL", "https://api-publica.obrasgov.gestao.gov.br/obras"
        ),
        page_size=int(os.environ.get("OBRASGOV_PAGE_SIZE", "200")),
        max_requests_per_minute=int(os.environ.get("OBRASGOV_MAX_REQUESTS_PER_MINUTE", "60")),
        request_timeout=int(os.environ.get("OBRASGOV_REQUEST_TIMEOUT", "30")),
        postgres_dsn=os.environ.get("POSTGRES_DSN"),
    )
