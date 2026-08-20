from ingestion.endpoints import EndpointSpec
from ingestion.extractor import iter_pages


class FakePaginatedClient:
    def __init__(self, pages):
        self._pages = pages
        self.calls: list[dict] = []

    def get(self, path, params=None):
        self.calls.append(dict(params or {}))
        page_number = params["pagina"]
        return self._pages[page_number - 1]


def test_iter_pages_walks_until_total_pages():
    pages = [
        {"data": [{"id": 1}], "total_pages": 2, "total_items": 2, "page_number": 1, "page_size": 1},
        {"data": [{"id": 2}], "total_pages": 2, "total_items": 2, "page_number": 2, "page_size": 1},
    ]
    client = FakePaginatedClient(pages)
    spec = EndpointSpec("x", "/x", "bronze.x")

    result = list(iter_pages(client, spec, page_size=1))

    assert result == [[{"id": 1}], [{"id": 2}]]
    assert [call["pagina"] for call in client.calls] == [1, 2]
    assert all(call["tamanho_da_pagina"] == 1 for call in client.calls)


def test_iter_pages_stops_on_empty_data_even_if_total_pages_is_wrong():
    pages = [{"data": [], "total_pages": 99, "total_items": 0, "page_number": 1, "page_size": 1}]
    client = FakePaginatedClient(pages)
    spec = EndpointSpec("x", "/x", "bronze.x")

    result = list(iter_pages(client, spec, page_size=1))

    assert result == [[]]


def test_iter_pages_non_paginated_endpoint_returns_single_wrapped_object():
    class FakeSingleClient:
        def get(self, path, params=None):
            return {"data_ultima_atualizacao": "2026-08-19T00:00:00"}

    spec = EndpointSpec("data-atualizacao", "/data-atualizacao", "bronze.data_atualizacao", paginated=False)

    result = list(iter_pages(FakeSingleClient(), spec, page_size=200))

    assert result == [[{"data_ultima_atualizacao": "2026-08-19T00:00:00"}]]
