# Brain Works Gov

Pipeline analítico de ponta a ponta sobre os dados abertos do **Obrasgov.br** — o Cadastro Integrado de Projetos de Investimentos da Administração Pública Federal (Decreto nº 10.496/2020). Extrai, versiona, modela e visualiza o ciclo de vida completo de mais de **130 mil obras públicas** em todo o Brasil: do cadastro orçamentário à conclusão (ou paralisação).

Ingestão em **Python** (ELT) → **PostgreSQL** em Arquitetura Medalhão (Bronze/Silver/Gold) → transformação e testes em **dbt** (Star Schema de Kimball) → orquestração em **Apache Airflow** via **Cosmos** → storytelling analítico no **Metabase**. Tudo containerizado com **Docker Compose**.

## Índice

- [Arquitetura](#arquitetura)
- [Contrato de dados da API](#contrato-de-dados-da-api)
- [Modelo dimensional (Star Schema)](#modelo-dimensional-star-schema)
- [Dashboards de storytelling analítico](#dashboards-de-storytelling-analítico)
- [Orquestração (Airflow + Cosmos)](#orquestração-airflow--cosmos)
- [Como executar](#como-executar)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Qualidade de dados e decisões de engenharia](#qualidade-de-dados-e-decisões-de-engenharia)
- [Status do projeto](#status-do-projeto)

## Arquitetura

```mermaid
flowchart LR
    API["API pública Obrasgov.br<br/>OpenAPI 3.1"]

    subgraph ingest["Ingestão (Python, ELT)"]
        PY["requests + backoff exponencial<br/>rate limit ~60 req/min<br/>paginação + batch insert"]
    end

    subgraph pg["PostgreSQL — Arquitetura Medalhão"]
        BZ[("Bronze<br/>JSONB raw")]
        SV[("Silver<br/>tipada, deduplicada")]
        GD[("Gold<br/>Star Schema Kimball")]
        BZ -->|"SQL: -&gt;&gt;, jsonb_array_elements<br/>cast estrito, higienização"| SV
        SV -->|"dbt run + dbt test<br/>dbt snapshot (SCD2)"| GD
    end

    subgraph orch["Orquestração"]
        AF["Apache Airflow<br/>+ Cosmos"]
    end

    subgraph viz["Consumo"]
        MB["Metabase<br/>storytelling analítico"]
    end

    API --> PY --> BZ
    AF -.->|"orquestra cada etapa"| ingest
    AF -.->|"tarefas granulares por model/teste"| pg
    GD --> MB

    style BZ fill:#cd7f32,color:#fff
    style SV fill:#b0b0b0,color:#000
    style GD fill:#d4af37,color:#000
```

Toda a stack roda em containers Docker numa rede *bridge* única (`docker-compose.yml`), com um único Postgres hospedando três bases lógicas separadas: o Data Warehouse (`obrasgov`), os metadados do Airflow (`airflow`) e os do Metabase (`metabase`).

## Contrato de dados da API

A spec de design original citava um único endpoint `/execucao-financeira` — **esse endpoint não existe** no ambiente novo da API (validado em produção contra `api-publica.obrasgov.gestao.gov.br/obras/openapi.json`, o ambiente legado descontinua em 31/08/2026). Os endpoints reais, mapeados em [`ingestion/endpoints.py`](ingestion/endpoints.py), são:

| Endpoint | Uso no modelo |
|---|---|
| `/projeto-investimento` | Dimensão central de projeto (~130k registros) |
| `/execucao-fisica` | Fato de vistoria/medição (~72k registros) |
| `/empenho` | Empenhos orçamentários — metade de `fct_execucao_financeira` (~89k) |
| `/contrato` | Contratos e aditivos — outra metade de `fct_execucao_financeira` (~7,6k) |
| `/geometria` | Georreferenciamento (WKT) |
| `/historico-situacao-cancelada-paralisada` | Histórico de cancelamento/paralisação |
| `/estudo-viabilidade` | Estudos de viabilidade |
| `/data-atualizacao` | Metadado de sincronização (não paginado) |

A execução financeira, portanto, é modelada pela **união** de `/empenho` (compromisso orçamentário) e `/contrato` (instrumento contratual) — não existe um único fluxo financeiro na fonte.

Paginação: `pagina` (1-indexed) + `tamanho_da_pagina` (máx. 200), resposta `{data, total_pages, total_items, page_number, page_size}`.

## Modelo dimensional (Star Schema)

```mermaid
erDiagram
    dim_projeto {
        varchar sk_projeto PK
        varchar id_projeto_investimento
        varchar situacao
        varchar eixo
        smallint ano_cadastro
    }
    dim_orgao {
        varchar sk_orgao PK
        varchar nome
        varchar cnpj
    }
    dim_localidade {
        varchar sk_localidade PK
        varchar uf
        varchar regiao
    }
    dim_tempo {
        integer sk_tempo PK
        date data
        smallint ano
    }
    fct_execucao_fisica {
        integer id_execucao_fisica PK
        varchar sk_projeto FK
        varchar sk_localidade FK
        integer sk_tempo FK
        decimal percentual_execucao_fisica
        integer dias_de_atraso_projetado
        varchar motivo_paralisacao
    }
    fct_execucao_financeira {
        varchar sk_execucao_financeira PK
        varchar sk_projeto FK
        varchar sk_orgao FK
        varchar sk_localidade FK
        integer sk_tempo FK
        varchar tipo_movimento
        decimal valor_principal
    }

    dim_projeto ||--o{ fct_execucao_fisica : ""
    dim_localidade ||--o{ fct_execucao_fisica : ""
    dim_tempo ||--o{ fct_execucao_fisica : ""
    dim_projeto ||--o{ fct_execucao_financeira : ""
    dim_orgao ||--o{ fct_execucao_financeira : ""
    dim_localidade ||--o{ fct_execucao_financeira : ""
    dim_tempo ||--o{ fct_execucao_financeira : ""
```

Duas tabelas fato, **deliberadamente separadas** — vistoria/medição (`fct_execucao_fisica`) e transacional financeira (`fct_execucao_financeira`) — para não misturar granularidades num *fan trap*: uma obra pode ter várias medições físicas e, independentemente, vários empenhos/contratos; consolidar as duas numa única fato infla as agregações.

`fct_execucao_financeira` é a união de `/empenho` (`tipo_movimento = 'EMPENHO'`) e `/contrato` (`'CONTRATO'`), discriminada por essa coluna, já que a fonte não expõe um fluxo financeiro único.

`dim_orgao` é uma dimensão conformada: reúne toda organização que aparece em qualquer papel — órgão responsável, executor, repassador, tomador, fornecedor de contrato ou credor de empenho.

Sobre essas seis tabelas, quatro **marts de apresentação** (`mart_risco_execucao`, `mart_pareto_motivos_paralisacao`, `mart_capital_congelado`, `mart_distribuicao_geografica`) alimentam diretamente o Metabase — ver seção seguinte.

**Qualidade (dbt)**: 35 testes automatizados — `unique`/`not_null` em todas as PKs e surrogate keys, `relationships` entre as fatos e suas dimensões, `accepted_values` no campo `situacao` (`Cadastrada`, `Em execução`, `Paralisada`, `Concluída`, `Cancelada`, `Inacabada` — os únicos valores observados numa amostragem de 5 mil projetos reais). Histórico de mudanças de status via `dbt snapshot` (SCD Type 2) em `snap_projeto_situacao`.

## Dashboards de storytelling analítico

Provisionados via API (`metabase/provision_dashboards.py`, idempotente — `make metabase-provision`), com dados reais de produção:

1. **Risco de gestão** — dispersão execução financeira × física por projeto. Isola o quadrante de risco: dinheiro empenhado/contratado sem obra física correspondente andando.
2. **Pareto de paralisações + capital congelado** — motivos de paralisação ranqueados (o principal, isoladamente, responde por **75,6%** dos projetos parados: *"Revisão de projeto básico"*) e o KPI de capital comprometido e não executado represado nesses projetos: **R$ 447,7 milhões em 814 obras**.
3. **Mapa coroplético por UF** — distribuição geográfica do investimento previsto, com filtro por ano de cadastro do projeto. Usa um GeoJSON customizado dos estados brasileiros (o Metabase só traz EUA/mundo por padrão).

## Orquestração (Airflow + Cosmos)

A DAG `obrasgov_pipeline` (`airflow/dags/obrasgov_pipeline_dag.py`):

```
wait_for_postgres (sensor)
  → ingest_obrasgov (Bronze)
    → build_silver_schema
      → load_silver (Bronze → Silver)
        → dbt_snapshot_projeto_situacao (SCD2)
        → dbt_gold (Cosmos: um model/teste = uma tarefa granular)
```

O Cosmos lê o grafo do dbt e expande cada model e cada teste em uma tarefa própria do Airflow — uma falha na camada Silver ou num teste específico da Gold é identificável de imediato, sem tratar `dbt run` como caixa-preta. Toda a DAG é idempotente: a Bronze é *append-only* com `batch_id`/`extracted_at` por execução, a Silver é *full-refresh* (`TRUNCATE` + `INSERT...SELECT`) e a Gold é sempre recriada do zero pelo dbt.

## Como executar

Pré-requisitos: Docker + Docker Compose.

```bash
cp .env.example .env        # ajuste os valores se quiser (senhas, chaves, etc.)
make up                     # sobe Postgres, Airflow (webserver+scheduler) e Metabase
make ingest                 # ingestão Bronze (todos os endpoints; ~15-20 min pelo rate limit)
make silver                 # Bronze -> Silver
make dbt-deps                # instala os packages do dbt (dbt_utils)
make dbt-run                 # Silver -> Gold
make dbt-test                 # 35 testes de qualidade
make dbt-snapshot            # captura o SCD2 de situação
make metabase-provision      # cria a conexão, o mapa do Brasil e o dashboard
```

- Airflow: `http://localhost:8080` (usuário/senha em `AIRFLOW_ADMIN_*` no `.env`)
- Metabase: `http://localhost:3000` (usuário/senha em `METABASE_ADMIN_*` no `.env`)

Depois do primeiro `make up`, a DAG `obrasgov_pipeline` no Airflow já roda o pipeline completo (ingestão → Silver → Gold → snapshot) sozinha, agendada diariamente — os comandos `make` acima são o caminho manual/de desenvolvimento para rodar cada etapa isoladamente.

Outros targets úteis: `make psql` (shell no Data Warehouse), `make dbt-docs` (documentação navegável do dbt), `make logs`, `make down`, `make clean` (derruba containers **e** volumes).

## Estrutura do repositório

```
ingestion/              # ELT em Python: HTTP client c/ backoff, paginação, batch insert
sql/bronze/              # DDL da camada Bronze (JSONB raw + auditoria)
sql/silver/              # DDL + transform Bronze -> Silver (flatten, cast, dedup, higienização)
dbt/brain_works_gov/
  models/staging/        # passthrough 1:1 sobre a Silver
  models/intermediate/    # regras de grão (dedup, união de organizações)
  models/marts/gold/       # Star Schema (dims + fatos) + marts de apresentação
  snapshots/                # SCD2 de situação do projeto
airflow/dags/              # DAG obrasgov_pipeline (Cosmos)
metabase/                  # provisionamento do dashboard via API
docker-compose.yml, Makefile, docker/postgres/
```

## Qualidade de dados e decisões de engenharia

Alguns achados reais ao validar o pipeline contra a API em produção (não hipotéticos — encontrados rodando com dados de verdade):

- **Coordenadas corrompidas na origem**: alguns `pins` de projeto vêm com `latitude`/`longitude` truncadas ou em UTM (metros) em vez de graus decimais. A Silver descarta para `NULL` qualquer valor fora do intervalo geográfico válido em vez de estourar o cast estrito.
- **`plano_interno` do empenho** excede o tamanho inicialmente estimado (`VARCHAR(50)` → `VARCHAR(100)`).
- **Capital congelado**: `valor_acumulado_contrato` frequentemente supera o valor original do contrato (aditivos elevam o executado acima do previsto). Sem piso em zero por lançamento, a sobre-execução em alguns contratos compensaria artificialmente o capital represado em outros, chegando a inverter o sinal do KPI.
- **Período do mapa geográfico**: apenas ~13% dos empenhos têm `data_emissao` preenchida na API. O mart de distribuição geográfica usa `ano_cadastro` do projeto (100% de cobertura) em vez da data do lançamento financeiro.
- **Dependências do Airflow x dbt**: o *constraints file* oficial do Airflow é obrigatório ao instalar dbt-core/Cosmos por cima da imagem base — sem ele, o resolver do pip trava em *ResolutionTooDeep*. Isso também fixa a versão real do dbt-core (1.8.x) mais atrás da mais recente, o que exigiu compatibilizar a sintaxe dos testes genéricos no `schema.yml`.

## Status do projeto

| # | Fase | Status |
|---|---|---|
| 1 | Ingestão Python (API Obrasgov) | ✅ |
| 2 | Camada Bronze (raw JSONB) | ✅ |
| 3 | Camada Silver (cleansed) | ✅ |
| 4 | Modelagem dbt — Camada Gold (Star Schema) | ✅ |
| 5 | Qualidade dbt + snapshots SCD2 | ✅ |
| 6 | Orquestração Airflow + Cosmos | ✅ |
| 7 | Infraestrutura Docker + Makefile | ✅ |
| 8 | Dashboards Metabase (storytelling analítico) | ✅ |
| 9 | README.md de apresentação | ✅ |

Acompanhamento detalhado das tarefas: board Kanban no Notion.
