import logging
import time

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

logger = logging.getLogger(__name__)


class RateLimiter:


    def __init__(self, max_requests_per_minute: int):
        self._min_interval = 60.0 / max_requests_per_minute if max_requests_per_minute > 0 else 0.0
        self._last_request_at: float | None = None

    def wait(self) -> None:
        if self._last_request_at is not None:
            elapsed = time.monotonic() - self._last_request_at
            remaining = self._min_interval - elapsed
            if remaining > 0:
                time.sleep(remaining)
        self._last_request_at = time.monotonic()


def build_session() -> requests.Session:
    session = requests.Session()
    retry = Retry(
        total=5,
        connect=5,
        read=5,
        backoff_factor=1.0,
        status_forcelist=(500, 502, 504),
        allowed_methods=("GET",),
    )
    adapter = HTTPAdapter(max_retries=retry)
    session.mount("https://", adapter)
    session.mount("http://", adapter)
    return session


class ObrasgovClient:


    def __init__(
        self,
        base_url: str,
        session: requests.Session | None = None,
        rate_limiter: RateLimiter | None = None,
        timeout: int = 30,
        max_backoff_attempts: int = 6,
    ):
        self._base_url = base_url.rstrip("/")
        self._session = session or build_session()
        self._rate_limiter = rate_limiter or RateLimiter(60)
        self._timeout = timeout
        self._max_backoff_attempts = max_backoff_attempts

    def get(self, path: str, params: dict | None = None) -> dict:
        url = f"{self._base_url}{path}"
        attempt = 0
        while True:
            self._rate_limiter.wait()
            response = self._session.get(url, params=params, timeout=self._timeout)
            if response.status_code in (429, 503):
                attempt += 1
                if attempt > self._max_backoff_attempts:
                    response.raise_for_status()
                delay = self._backoff_delay(response, attempt)
                logger.warning(
                    "HTTP %s em %s (tentativa %s/%s). Aguardando %.1fs antes de tentar novamente.",
                    response.status_code,
                    url,
                    attempt,
                    self._max_backoff_attempts,
                    delay,
                )
                time.sleep(delay)
                continue
            response.raise_for_status()
            return response.json()

    @staticmethod
    def _backoff_delay(response: requests.Response, attempt: int) -> float:
        retry_after = response.headers.get("Retry-After")
        if retry_after is not None:
            try:
                return float(retry_after)
            except ValueError:
                pass
        return float(min(2**attempt, 60))
