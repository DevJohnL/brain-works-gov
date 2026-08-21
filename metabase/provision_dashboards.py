
import json
import os
import time
import urllib.error
import urllib.request

METABASE_URL = os.environ.get("METABASE_URL", "http://localhost:3000")
METABASE_ADMIN_EMAIL = os.environ.get("METABASE_ADMIN_EMAIL", "admin@brainworksgov.local")
METABASE_ADMIN_PASSWORD = os.environ.get("METABASE_ADMIN_PASSWORD", "BrainWorksGov#2026")
METABASE_ADMIN_FIRST_NAME = os.environ.get("METABASE_ADMIN_FIRST_NAME", "Admin")
METABASE_ADMIN_LAST_NAME = os.environ.get("METABASE_ADMIN_LAST_NAME", "BrainWorksGov")

DB_HOST = os.environ.get("POSTGRES_HOST_FOR_METABASE", "postgres")
DB_PORT = int(os.environ.get("POSTGRES_PORT", "5432"))
DB_NAME = os.environ.get("POSTGRES_DB", "obrasgov")
DB_USER = os.environ.get("POSTGRES_USER", "obrasgov")
DB_PASSWORD = os.environ.get("POSTGRES_PASSWORD", "obrasgov")
DB_DISPLAY_NAME = "Obrasgov DW"

BRAZIL_GEOJSON_URL = (
    "https://raw.githubusercontent.com/codeforamerica/click_that_hood/"
    "master/public/data/brazil-states.geojson"
)

DASHBOARD_NAME = "Obrasgov.br - Storytelling Analitico"

CARD_DEFS = [
    {
        "key": "risco",
        "name": "Risco de Gestao: Execucao Financeira x Fisica",
        "sql": (
            "select nome, situacao, uf, percentual_execucao_fisica, "
            "percentual_execucao_financeira, valor_previsto "
            "from gold.mart_risco_execucao where percentual_execucao_financeira is not null"
        ),
        "display": "scatter",
        "visualization_settings": {
            "graph.dimensions": ["percentual_execucao_fisica"],
            "graph.metrics": ["percentual_execucao_financeira"],
            "graph.x_axis.title_text": "% Execucao Fisica",
            "graph.y_axis.title_text": "% Execucao Financeira",
        },
        "layout": {"row": 0, "col": 0, "size_x": 12, "size_y": 8},
    },
    {
        "key": "capital",
        "name": "Capital Congelado em Projetos Paralisados",
        "sql": "select valor_total_congelado from gold.mart_capital_congelado",
        "display": "scalar",
        "visualization_settings": {},
        "layout": {"row": 8, "col": 0, "size_x": 4, "size_y": 4},
    },
    {
        "key": "pareto",
        "name": "Pareto de Motivos de Paralisacao",
        "sql": (
            "select motivo_paralisacao, qtd_projetos, pct_projetos_cumulativo "
            "from gold.mart_pareto_motivos_paralisacao order by qtd_projetos desc"
        ),
        "display": "combo",
        "visualization_settings": {
            "graph.dimensions": ["motivo_paralisacao"],
            "graph.metrics": ["qtd_projetos", "pct_projetos_cumulativo"],
            "series_settings": {"pct_projetos_cumulativo": {"display": "line"}},
        },
        "layout": {"row": 8, "col": 4, "size_x": 8, "size_y": 8},
    },
    {
        "key": "geo",
        "name": "Distribuicao Geografica dos Investimentos por UF",
        "sql": (
            "select uf, sum(valor_total_previsto) as valor_total_previsto, "
            "sum(qtd_projetos) as qtd_projetos "
            "from gold.mart_distribuicao_geografica group by uf"
        ),
        "display": "map",
        "visualization_settings": {
            "map.type": "region",
            "map.region": "brazil_states",
            "map.metric_column": "valor_total_previsto",
            "map.dimension_column": "uf",
        },
        "layout": {"row": 16, "col": 0, "size_x": 12, "size_y": 9},
    },
]


def _request(method, path, session=None, payload=None):
    req = urllib.request.Request(
        url=METABASE_URL + path,
        data=json.dumps(payload).encode("utf-8") if payload is not None else None,
        headers={
            "Content-Type": "application/json",
            **({"X-Metabase-Session": session} if session else {}),
        },
        method=method,
    )
    try:
        resp = urllib.request.urlopen(req)
        body = resp.read()
        return resp.status, (json.loads(body) if body else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()


def ensure_session():
    _, props = _request("GET", "/api/session/properties")
    if not props.get("has-user-setup"):
        payload = {
            "token": props["setup-token"],
            "user": {
                "first_name": METABASE_ADMIN_FIRST_NAME,
                "last_name": METABASE_ADMIN_LAST_NAME,
                "email": METABASE_ADMIN_EMAIL,
                "password": METABASE_ADMIN_PASSWORD,
                "site_name": "Brain Works Gov",
            },
            "prefs": {"site_name": "Brain Works Gov", "site_locale": "pt-BR"},
        }
        status, body = _request("POST", "/api/setup", payload=payload)
        if status != 200:
            raise SystemExit(f"Falha no setup inicial do Metabase: {status} {body}")
        return body["id"]

    status, body = _request(
        "POST",
        "/api/session",
        payload={"username": METABASE_ADMIN_EMAIL, "password": METABASE_ADMIN_PASSWORD},
    )
    if status != 200:
        raise SystemExit(f"Falha no login do Metabase: {status} {body}")
    return body["id"]


def ensure_database(session):
    _, dbs = _request("GET", "/api/database", session=session)
    for d in dbs.get("data", []):
        if d.get("name") == DB_DISPLAY_NAME:
            return d["id"]

    payload = {
        "engine": "postgres",
        "name": DB_DISPLAY_NAME,
        "details": {
            "host": DB_HOST,
            "port": DB_PORT,
            "dbname": DB_NAME,
            "user": DB_USER,
            "password": DB_PASSWORD,
            "ssl": False,
        },
    }
    status, body = _request("POST", "/api/database", session=session, payload=payload)
    if status != 200:
        raise SystemExit(f"Falha ao criar a conexão com o Data Warehouse: {status} {body}")
    db_id = body["id"]

    for _ in range(60):
        _, db = _request("GET", f"/api/database/{db_id}", session=session)
        if db.get("initial_sync_status") == "complete":
            break
        time.sleep(2)
    return db_id


def ensure_brazil_geojson(session):
    _, current = _request("GET", "/api/setting/custom-geojson", session=session)
    if "brazil_states" in (current or {}):
        return
    merged = dict(current or {})
    merged["brazil_states"] = {
        "name": "Brasil (UFs)",
        "url": BRAZIL_GEOJSON_URL,
        "region_key": "sigla",
        "region_name": "name",
        "builtin": False,
    }
    status, body = _request(
        "PUT", "/api/setting", session=session, payload={"custom-geojson": merged}
    )
    if status != 204:
        raise SystemExit(f"Falha ao registrar o mapa customizado do Brasil: {status} {body}")


def ensure_cards(session, db_id):
    _, existing = _request("GET", "/api/card", session=session)
    by_name = {c["name"]: c["id"] for c in existing}

    card_ids = {}
    for card in CARD_DEFS:
        if card["name"] in by_name:
            card_ids[card["key"]] = by_name[card["name"]]
            continue
        payload = {
            "name": card["name"],
            "dataset_query": {
                "type": "native",
                "native": {"query": card["sql"], "template-tags": {}},
                "database": db_id,
            },
            "display": card["display"],
            "visualization_settings": card["visualization_settings"],
            "collection_id": None,
        }
        status, body = _request("POST", "/api/card", session=session, payload=payload)
        if status != 200:
            raise SystemExit(f"Falha ao criar o card '{card['name']}': {status} {body}")
        card_ids[card["key"]] = body["id"]
    return card_ids


def ensure_dashboard(session, card_ids):
    _, existing = _request("GET", "/api/dashboard", session=session)
    dash_id = next((d["id"] for d in existing if d["name"] == DASHBOARD_NAME), None)

    if dash_id is None:
        payload = {
            "name": DASHBOARD_NAME,
            "description": (
                "Tres eixos de storytelling: risco de gestao, Pareto de "
                "paralisacoes + capital congelado, distribuicao geografica."
            ),
        }
        status, body = _request("POST", "/api/dashboard", session=session, payload=payload)
        if status != 200:
            raise SystemExit(f"Falha ao criar o dashboard: {status} {body}")
        dash_id = body["id"]

    layout = [
        {"id": -(i + 1), "card_id": card_ids[card["key"]], **card["layout"]}
        for i, card in enumerate(CARD_DEFS)
    ]
    status, body = _request(
        "PUT", f"/api/dashboard/{dash_id}/cards", session=session, payload={"cards": layout}
    )
    if status != 200:
        raise SystemExit(f"Falha ao montar o dashboard: {status} {body}")
    return dash_id


def main():
    session = ensure_session()
    db_id = ensure_database(session)
    ensure_brazil_geojson(session)
    card_ids = ensure_cards(session, db_id)
    dash_id = ensure_dashboard(session, card_ids)
    print(f"Dashboard provisionado: {METABASE_URL}/dashboard/{dash_id}")


if __name__ == "__main__":
    main()
