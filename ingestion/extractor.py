from collections.abc import Iterator
from typing import Any, Protocol

from .endpoints import EndpointSpec


class SupportsGet(Protocol):
    def get(self, path: str, params: dict | None = None) -> dict: ...


def iter_pages(
    client: SupportsGet,
    spec: EndpointSpec,
    page_size: int,
    extra_params: dict[str, Any] | None = None,
) -> Iterator[list[dict[str, Any]]]:

    if not spec.paginated:
        yield [client.get(spec.path)]
        return

    page = 1
    while True:
        params = dict(extra_params or {})
        params["pagina"] = page
        params["tamanho_da_pagina"] = page_size
        payload = client.get(spec.path, params=params)
        data = payload.get("data", [])
        yield data

        total_pages = payload.get("total_pages", page)
        if not data or page >= total_pages:
            break
        page += 1
