
import json
import os
import time
import urllib.error
import urllib.request

WEB_CONFIG_PATH = os.path.join(os.path.dirname(__file__), "..", "web", "config.js")

METABASE_URL = os.environ.get("METABASE_URL", "http://localhost:3000")
METABASE_PUBLIC_URL = os.environ.get("METABASE_PUBLIC_URL", METABASE_URL)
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

AIRFLOW_API_USER = os.environ.get("AIRFLOW_API_USER", "web_trigger")
AIRFLOW_API_PASSWORD = os.environ.get("AIRFLOW_API_PASSWORD", "BrainWorksGovWeb#2026")
AIRFLOW_PUBLIC_URL = os.environ.get("AIRFLOW_PUBLIC_URL", "http://localhost:8080")
POSTGREST_PUBLIC_URL = os.environ.get("POSTGREST_PUBLIC_URL", "http://localhost:3001")

BRAZIL_GEOJSON_URL = (
    "https://raw.githubusercontent.com/codeforamerica/click_that_hood/"
    "master/public/data/brazil-states.geojson"
)

DASHBOARD_NAME = "Obrasgov.br - Storytelling Analitico"

DATA_INICIO_PARAMETER_ID = "d6a1f6b2-19d4-4c9e-9d2a-2f9b6f6a10a1"
DATA_INICIO_TAG_ID = "b7a2f6c3-2ae5-4d0f-8e3b-3a0c7f7b21b2"
FINANCEIRO_MENSAL_TAG_ID = "c1e4a9d5-6f3b-4a2e-9c1d-8b2f5e7a3c44"

DASHBOARD_PARAMETERS = [
    {
        "id": DATA_INICIO_PARAMETER_ID,
        "name": "Início previsto a partir de",
        "slug": "data_inicio",
        "type": "date/single",
        "sectionId": "date",
        "default": "2023-01-01",
    }
]


def currency_column_settings(*column_names, decimals=1, scale=0.000001, suffix=" M"):
    return {
        json.dumps(["name", name]): {
            "number_style": "currency",
            "currency": "BRL",
            "currency_style": "symbol",
            "decimals": decimals,
            "scale": scale,
            "suffix": suffix,
        }
        for name in column_names
    }


def currency_billions_column_settings(*column_names, decimals=1):
    return currency_column_settings(*column_names, decimals=decimals, scale=0.000000001, suffix=" B")


def percent_column_settings(*column_names, decimals=0):
    return {
        json.dumps(["name", name]): {
            "number_style": "decimal",
            "suffix": "%",
            "decimals": decimals,
        }
        for name in column_names
    }


CARD_DEFS = [
    {
        "key": "risco",
        "name": "Top 15 Obras com Maior Descompasso entre Execucao Financeira e Fisica",
        "sql": (
            "select nome as \"Obra\", "
            "percentual_execucao_financeira as \"% Execucao Financeira\", "
            "percentual_execucao_fisica as \"% Execucao Fisica\", "
            "(percentual_execucao_financeira - percentual_execucao_fisica) as \"Descompasso (p.p.)\" "
            "from gold.mart_risco_execucao "
            "where percentual_execucao_financeira is not null and percentual_execucao_fisica is not null "
            # so o caso de risco de gestao: dinheiro ja gasto adiantado em relacao ao avanco fisico.
            # o caso inverso (obra concluida sem lancamento financeiro na fonte) e' gap de dados, nao risco.
            "and percentual_execucao_financeira > percentual_execucao_fisica "
            "[[and dt_inicial_prevista >= {{data_inicio}}]] "
            "order by \"Descompasso (p.p.)\" desc limit 15"
        ),
        "template_tags": {
            "data_inicio": {
                "id": DATA_INICIO_TAG_ID,
                "name": "data_inicio",
                "display-name": "Início previsto a partir de",
                "type": "date",
                "default": "2023-01-01",
            }
        },
        "parameter_mappings": [
            {
                "parameter_id": DATA_INICIO_PARAMETER_ID,
                "target": ["variable", ["template-tag", "data_inicio"]],
            }
        ],
        "display": "row",
        "visualization_settings": {
            "graph.dimensions": ["Obra"],
            "graph.metrics": ["% Execucao Financeira", "% Execucao Fisica"],
            "graph.x_axis.title_text": "Obra",
            "graph.y_axis.title_text": "Percentual de execução (%)",
            "graph.show_values": True,
            "graph.max_categories": 20,
            "column_settings": percent_column_settings(
                "% Execucao Financeira", "% Execucao Fisica", "Descompasso (p.p.)"
            ),
        },
        "layout": {"row": 0, "col": 0, "size_x": 24, "size_y": 11},
    },
    {
        "key": "capital",
        "name": "Capital Congelado em Projetos Paralisados",
        "sql": "select valor_total_congelado from gold.mart_capital_congelado",
        "display": "scalar",
        "visualization_settings": {
            "column_settings": currency_column_settings("valor_total_congelado"),
        },
        "layout": {"row": 11, "col": 0, "size_x": 4, "size_y": 9},
    },
    {
        "key": "pareto",
        "name": "Top 10 Motivos de Paralisacao",
        "sql": (
            "with ranked as ("
            "  select motivo_paralisacao, qtd_projetos,"
            "  row_number() over (order by qtd_projetos desc) as rn"
            "  from gold.mart_pareto_motivos_paralisacao"
            ") "
            "select \"Motivo\", \"Quantidade de Obras\" from ("
            "  select motivo_paralisacao as \"Motivo\", qtd_projetos as \"Quantidade de Obras\", 0 as ord"
            "  from ranked where rn <= 9"
            "  union all"
            "  select 'Outros' as \"Motivo\", sum(qtd_projetos) as \"Quantidade de Obras\", 1 as ord"
            "  from ranked where rn > 9"
            "  having sum(qtd_projetos) > 0"
            ") x order by ord, \"Quantidade de Obras\" desc"
        ),
        "display": "row",
        "visualization_settings": {
            "graph.dimensions": ["Motivo"],
            "graph.metrics": ["Quantidade de Obras"],
            "graph.show_values": True,
            "graph.x_axis.title_text": "Motivo",
            "graph.y_axis.title_text": "Quantidade de Obras",
        },
        "layout": {"row": 11, "col": 4, "size_x": 20, "size_y": 9},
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
            "map.metric": "valor_total_previsto",
            "map.dimension": "uf",
            "column_settings": currency_billions_column_settings("valor_total_previsto"),
        },
        "layout": {"row": 20, "col": 0, "size_x": 8, "size_y": 9},
    },
    {
        "key": "ranking_uf",
        "name": "Ranking de Investimento Previsto por UF",
        "sql": (
            "select uf as \"UF\", sum(valor_total_previsto) as \"Investimento Previsto\" "
            "from gold.mart_distribuicao_geografica group by uf order by 2 desc"
        ),
        "display": "row",
        "visualization_settings": {
            "graph.dimensions": ["UF"],
            "graph.metrics": ["Investimento Previsto"],
            "graph.show_values": True,
            "column_settings": currency_billions_column_settings("Investimento Previsto"),
        },
        "layout": {"row": 20, "col": 8, "size_x": 16, "size_y": 9},
    },
    {
        "key": "vg_qtd_obras",
        "name": "Obras no Nordeste",
        "sql": "select qtd_obras from gold.mart_visao_geral_nordeste",
        "display": "scalar",
        "visualization_settings": {},
        "layout": {"row": 29, "col": 8, "size_x": 6, "size_y": 5},
    },
    {
        "key": "vg_valor_previsto",
        "name": "Investimento Previsto (Nordeste)",
        "sql": "select valor_total_previsto from gold.mart_visao_geral_nordeste",
        "display": "scalar",
        "visualization_settings": {
            "column_settings": currency_billions_column_settings("valor_total_previsto"),
        },
        "layout": {"row": 29, "col": 0, "size_x": 4, "size_y": 5},
    },
    {
        "key": "vg_valor_executado",
        "name": "Investimento Executado (Nordeste)",
        "sql": "select valor_total_executado from gold.mart_visao_geral_nordeste",
        "display": "scalar",
        "visualization_settings": {
            "column_settings": currency_billions_column_settings("valor_total_executado"),
        },
        "layout": {"row": 29, "col": 4, "size_x": 4, "size_y": 5},
    },
    {
        "key": "vg_pct_execucao",
        "name": "Execucao Fisica Media",
        "sql": "select pct_execucao_media from gold.mart_visao_geral_nordeste",
        "display": "scalar",
        "visualization_settings": {},
        "layout": {"row": 29, "col": 14, "size_x": 5, "size_y": 5},
    },
    {
        "key": "vg_qtd_paralisadas",
        "name": "Obras Paralisadas (Nordeste)",
        "sql": "select qtd_paralisadas from gold.mart_visao_geral_nordeste",
        "display": "scalar",
        "visualization_settings": {},
        "layout": {"row": 29, "col": 19, "size_x": 5, "size_y": 5},
    },
    {
        "key": "financeiro_mensal",
        "name": "Execucao Financeira Mensal",
        "sql": (
            "select mes, valor_planejado, valor_executado "
            "from gold.mart_execucao_financeira_mensal "
            "where 1=1 [[and mes >= {{data_inicio}}]] "
            "order by mes"
        ),
        "template_tags": {
            "data_inicio": {
                "id": FINANCEIRO_MENSAL_TAG_ID,
                "name": "data_inicio",
                "display-name": "Início previsto a partir de",
                "type": "date",
                "default": "2023-01-01",
            }
        },
        "parameter_mappings": [
            {
                "parameter_id": DATA_INICIO_PARAMETER_ID,
                "target": ["variable", ["template-tag", "data_inicio"]],
            }
        ],
        "display": "line",
        "visualization_settings": {
            "graph.dimensions": ["mes"],
            "graph.metrics": ["valor_planejado", "valor_executado"],
            "graph.x_axis.title_text": "Mes",
            "graph.y_axis.title_text": "Valor (R$)",
            "column_settings": currency_billions_column_settings("valor_planejado", "valor_executado"),
        },
        "layout": {"row": 34, "col": 0, "size_x": 24, "size_y": 8},
    },
    {
        "key": "eixo",
        "name": "Distribuicao de Investimento por Eixo",
        "sql": (
            "select eixo, qtd_projetos, valor_previsto "
            "from gold.mart_distribuicao_por_eixo order by valor_previsto desc"
        ),
        "display": "pie",
        "visualization_settings": {
            "pie.dimension": "eixo",
            "pie.metric": "valor_previsto",
            "pie.show_legend": True,
            "pie.percent_visibility": "legend",
            "version": 2,
            "column_settings": currency_billions_column_settings("valor_previsto"),
        },
        "layout": {"row": 42, "col": 0, "size_x": 24, "size_y": 9},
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
    try:
        _, current = _request("GET", "/api/setting/custom-geojson", session=session)
        expected = {
            "name": "Brasil (UFs)",
            "url": BRAZIL_GEOJSON_URL,
            "region_key": "sigla",
            "region_name": "name",
            "builtin": False,
        }
        if (current or {}).get("brazil_states") == expected:
            return
        merged = dict(current or {})
        merged["brazil_states"] = expected
        status, body = _request(
            "PUT", "/api/setting", session=session, payload={"custom-geojson": merged}
        )
        if status != 204:
            print(f"[aviso] Falha ao registrar o mapa customizado do Brasil: {status} {body}")
    except Exception as exc:
        print(f"[aviso] Falha ao registrar o mapa customizado do Brasil: {exc}")


def ensure_cards(session, db_id):
    _, existing = _request("GET", "/api/card", session=session)
    by_name = {c["name"]: c["id"] for c in existing}

    card_ids = {}
    for card in CARD_DEFS:
        payload = {
            "name": card["name"],
            "dataset_query": {
                "type": "native",
                "native": {
                    "query": card["sql"],
                    "template-tags": card.get("template_tags", {}),
                },
                "database": db_id,
            },
            "display": card["display"],
            "visualization_settings": card["visualization_settings"],
        }
        if card["name"] in by_name:
            card_id = by_name[card["name"]]
            status, body = _request(
                "PUT", f"/api/card/{card_id}", session=session, payload=payload
            )
            if status != 200:
                raise SystemExit(f"Falha ao atualizar o card '{card['name']}': {status} {body}")
            card_ids[card["key"]] = card_id
            continue
        status, body = _request(
            "POST", "/api/card", session=session, payload={**payload, "collection_id": None}
        )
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
        {
            "id": -(i + 1),
            "card_id": card_ids[card["key"]],
            "parameter_mappings": card.get("parameter_mappings", []),
            **card["layout"],
        }
        for i, card in enumerate(CARD_DEFS)
    ]
    status, body = _request(
        "PUT", f"/api/dashboard/{dash_id}/cards", session=session, payload={"cards": layout}
    )
    if status != 200:
        raise SystemExit(f"Falha ao montar o dashboard: {status} {body}")

    status, body = _request(
        "PUT",
        f"/api/dashboard/{dash_id}",
        session=session,
        payload={"parameters": DASHBOARD_PARAMETERS},
    )
    if status != 200:
        raise SystemExit(f"Falha ao configurar os filtros do dashboard: {status} {body}")
    return dash_id


def ensure_public_sharing(session):
    status, body = _request(
        "PUT", "/api/setting/enable-public-sharing", session=session, payload={"value": True}
    )
    if status not in (200, 204):
        raise SystemExit(f"Falha ao habilitar Public Sharing: {status} {body}")


def ensure_public_dashboard_url(session, dash_id):
    _, dash = _request("GET", f"/api/dashboard/{dash_id}", session=session)
    public_uuid = dash.get("public_uuid")
    if not public_uuid:
        status, body = _request(
            "POST", f"/api/dashboard/{dash_id}/public_link", session=session
        )
        if status != 200:
            raise SystemExit(f"Falha ao gerar o link publico do dashboard: {status} {body}")
        public_uuid = body["uuid"]
    return f"{METABASE_PUBLIC_URL}/public/dashboard/{public_uuid}"


def ensure_public_card_urls(session, card_ids):
    urls = {}
    for key, card_id in card_ids.items():
        _, card = _request("GET", f"/api/card/{card_id}", session=session)
        public_uuid = card.get("public_uuid")
        if not public_uuid:
            status, body = _request("POST", f"/api/card/{card_id}/public_link", session=session)
            if status != 200:
                raise SystemExit(f"Falha ao gerar o link publico do card '{key}': {status} {body}")
            public_uuid = body["uuid"]
        urls[key] = f"{METABASE_PUBLIC_URL}/public/question/{public_uuid}"
    return urls


def write_web_config(metabase_dashboard_url, metabase_card_urls):
    os.makedirs(os.path.dirname(WEB_CONFIG_PATH), exist_ok=True)
    config = {
        "metabaseDashboardUrl": metabase_dashboard_url,
        "metabaseCardUrls": metabase_card_urls,
        "airflowUrl": AIRFLOW_PUBLIC_URL,
        "airflowUser": AIRFLOW_API_USER,
        "airflowPassword": AIRFLOW_API_PASSWORD,
        "postgrestUrl": POSTGREST_PUBLIC_URL,
    }
    with open(WEB_CONFIG_PATH, "w", encoding="utf-8") as f:
        f.write("window.BWG_CONFIG = " + json.dumps(config, ensure_ascii=False, indent=2) + ";\n")


def main():
    session = ensure_session()
    db_id = ensure_database(session)
    ensure_brazil_geojson(session)
    card_ids = ensure_cards(session, db_id)
    dash_id = ensure_dashboard(session, card_ids)
    ensure_public_sharing(session)
    public_url = ensure_public_dashboard_url(session, dash_id)
    card_urls = ensure_public_card_urls(session, card_ids)
    write_web_config(public_url, card_urls)
    print(f"Dashboard provisionado: {METABASE_PUBLIC_URL}/dashboard/{dash_id}")
    print(f"Link publico (usado pelo front-end): {public_url}")
    print(f"Links publicos dos cards: {card_urls}")


if __name__ == "__main__":
    main()
