import json
from unittest.mock import MagicMock

import pytest
import requests

from ingestion.http_client import ObrasgovClient, RateLimiter


def _response(status_code: int, json_data: dict | None = None, headers: dict | None = None) -> requests.Response:
    response = requests.Response()
    response.status_code = status_code
    response.headers.update(headers or {})
    response._content = json.dumps(json_data or {}).encode("utf-8")
    return response


def test_get_retries_on_429_then_succeeds(monkeypatch):
    session = MagicMock()
    session.get.side_effect = [
        _response(429, headers={"Retry-After": "0"}),
        _response(200, json_data={"ok": True}),
    ]
    sleeps: list[float] = []
    monkeypatch.setattr("ingestion.http_client.time.sleep", lambda seconds: sleeps.append(seconds))

    client = ObrasgovClient(
        base_url="https://example.test",
        session=session,
        rate_limiter=RateLimiter(max_requests_per_minute=0),
    )

    result = client.get("/foo")

    assert result == {"ok": True}
    assert session.get.call_count == 2
    assert sleeps == [0.0]


def test_get_raises_after_exhausting_backoff_attempts(monkeypatch):
    session = MagicMock()
    session.get.return_value = _response(503)
    monkeypatch.setattr("ingestion.http_client.time.sleep", lambda seconds: None)

    client = ObrasgovClient(
        base_url="https://example.test",
        session=session,
        rate_limiter=RateLimiter(max_requests_per_minute=0),
        max_backoff_attempts=2,
    )

    with pytest.raises(requests.exceptions.HTTPError):
        client.get("/foo")

    assert session.get.call_count == 3


def test_rate_limiter_sleeps_for_remaining_interval(monkeypatch):
    times = iter([0.0, 0.1, 0.1])
    monkeypatch.setattr("ingestion.http_client.time.monotonic", lambda: next(times))
    sleeps: list[float] = []
    monkeypatch.setattr("ingestion.http_client.time.sleep", lambda seconds: sleeps.append(seconds))

    limiter = RateLimiter(max_requests_per_minute=60)
    limiter.wait()
    limiter.wait()

    assert sleeps == [pytest.approx(0.9)]
