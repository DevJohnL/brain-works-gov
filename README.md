# Brain Works Gov

Pipeline analítico de ponta a ponta sobre os dados abertos do **Obrasgov.br** — o Cadastro Integrado de Projetos de Investimentos da Administração Pública Federal (Decreto nº 10.496/2020). Extrai, versiona, modela e visualiza o ciclo de vida completo das obras públicas da **região Nordeste** (~45,7 mil projetos): do cadastro orçamentário à conclusão (ou paralisação).

Ingestão em **Python** (ELT) → **PostgreSQL** em Arquitetura Medalhão (Bronze/Silver/Gold) → transformação e testes em **dbt** (Star Schema de Kimball) → orquestração em **Apache Airflow** via **Cosmos** → storytelling analítico no **Metabase**, consumido por um **front-end** próprio (mapa interativo + painel de monitoramento, identidade visual inspirada no [GovHub](https://gov-hub.io/govhub/dashboards/)). Tudo containerizado com **Docker Compose** — `make up` sobe a stack inteira **já com dados reais pré-carregados**, sem esperar a ingestão em tempo real.

## Índice

- [Escopo: Nordeste e período 2023–2026](#escopo-nordeste-e-período-20232026)
- [Front-end de apresentação](#front-end-de-apresentação)
- [Arquitetura](#arquitetura)
- [Contrato de dados da API](#contrato-de-dados-da-api)
- [Modelo dimensional (Star Schema)](#modelo-dimensional-star-schema)
- [Dashboards de storytelling analítico](#dashboards-de-storytelling-analítico)
- [Orquestração (Airflow + Cosmos)](#orquestração-airflow--cosmos)
- [Como executar](#como-executar)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Qualidade de dados e decisões de engenharia](#qualidade-de-dados-e-decisões-de-engenharia)
- [Status do projeto](#status-do-projeto)

## Escopo: Nordeste e período 2023–2026

A partir da Etapa 03, o sistema opera só com obras das 9 UFs do Nordeste (`AL, BA, CE, MA, PB, PE, PI, RN, SE`) — decisão deliberada para a experiência de apresentação não depender de uma máquina robusta. O filtro entra a partir da **Silver** (`silver.is_nordeste(uf)`, em `sql/silver/001_create_schema.sql`); a ingestão Python e a Bronze continuam trazendo o Brasil inteiro, sem alteração.

Pelo mesmo racional, o escopo temporal também é restrito a projetos com **data de início prevista (`dt_inicial_prevista`) entre 01/01/2023 e 31/12/2026** (`silver.is_periodo_valido(dt_inicial_prevista)`, mesmo arquivo). Dois motivos: (i) a necessidade real de análise deste projeto não remonta a mais que os últimos anos — não há valor analítico em obras iniciadas há décadas; (ii) a própria API do Obrasgov é sensivelmente mais consistente para projetos a partir de 2023, com menos lacunas de preenchimento nos campos usados pelo pipeline. Assim como no filtro geográfico, a Bronze continua trazendo o histórico completo sem alteração — o corte é só na Silver.

| | Brasil (antes) | Nordeste (agora) | Redução |
|---|---|---|---|
| Projetos | 130.101 | 45.678 | -64,9% |
| Lançamentos financeiros | 96.725 | 32.658 | -66,2% |
| Pins no mapa (após filtro geográfico da Etapa 04) | 193.966 | 77.146 | -60,2% |
| Seed pré-ingerido | ~80 MB | ~30 MB | -61% |

Como não há FK entre as tabelas Silver (cada uma lê direto do bronze correspondente), os dois filtros (geográfico e de período) são replicados juntos nos 4 pontos de entrada (`projeto_investimento`, `execucao_fisica`, `empenho`, `contrato`) — ver `sql/silver/002_transform_load.sql`. A partir daí, staging/marts do dbt herdam ambos os filtros automaticamente, sem precisar de mudança model a model.

## Front-end de apresentação

Uma página própria (HTML/CSS/JS puro, sem framework nem build step) reaproveita a camada de BI já construída em vez de duplicar lógica de gráfico — ela só embute o que o Metabase já provisiona e lê a camada Gold direto via PostgREST. Ela existe como demonstração de uma **segunda forma de consumir os mesmos dados**: sem depender de uma ferramenta de BI, direto da camada Gold via API, complementando o Metabase em vez de substituí-lo.

O objetivo central não é a interface em si, mas o **storytelling analítico**: cada tela é construída para responder a uma pergunta de gestão pública específica — não para exibir dados brutos. As decisões de visualização seguem essa lógica de negócio, não estética:

**Mapa de obras** (`web/mapa.html`) — Leaflet + clusterização, um pin por obra do Nordeste (~45 mil), colorido por situação (vermelho para status ruins/críticos — Paralisada, Inacabada, Cancelada —, verde para Concluída, com glifo próprio em cada cor, já que várias categorias num mapa não passam no teste de distinção por cor para daltonismo — a cor nunca é o único canal). A pergunta de negócio por trás é "onde estão os investimentos em risco?", então o mapa prioriza achar rapidamente obras problemáticas por região. Clique num pin abre um modal com endereço, datas, execução física e financeira.

**Painel de Planejamento e Monitoramento** (`web/index.html`, página inicial) — cada seção abre com a **pergunta de gestão que o(s) gráfico(s) respondem**, antes do(s) card(s), para deixar explícita a decisão que aquele dado apoia:

- *"Quanto o Nordeste está investindo em obras públicas?"* — KPIs de visão geral (nativos, direto do PostgREST — sem iframe): obras no Nordeste, investimento previsto/executado, execução física média, obras paralisadas. Valores monetários abreviados para milhões (ex. "R$424M").
- *"Em que tipo de obra esse investimento está concentrado?"* — donut de distribuição por eixo, com percentuais sempre visíveis (sem depender de hover).
- *"Existe dinheiro gasto sem a obra correspondente andando?"* — barras com o Top 15 de obras com maior descompasso entre execução financeira e física.
- *"Quais motivos mais paralisam obras — e quanto isso custa?"* — funil com o Top 10 motivos de paralisação + capital congelado.
- *"Como a execução financeira evolui mês a mês?"* — linha planejado x executado.
- *"Como o investimento se distribui entre os estados do Nordeste?"* — mapa por UF + ranking em barras ao lado, servindo como legenda explícita (sem depender de hover no mapa).
- *"Quais obras estão mais atrasadas em relação ao prazo previsto?"* — tabela de **Vigência e Progresso** com barra de progresso real, componente próprio em HTML/JS lendo `mart_obras_vigencia` via PostgREST (Metabase não tem um gráfico nativo pra isso).

**Botão "Atualizar dados"** — dispara a DAG `obrasgov_pipeline` direto do browser via API REST do Airflow (CORS + usuário dedicado `web_trigger`, role `Op`) e acompanha o status por polling. O mapa e o painel continuam mostrando os dados já carregados enquanto a ingestão roda em segundo plano — sem travar a demonstração.

**Aviso de inconsistência da fonte** — quando `valor_previsto` de uma obra vem 0/nulo mesmo depois da correção da Etapa 04 (7 casos reais, ver achados abaixo), o mapa e a tabela de Vigência mostram "⚠ valor previsto não informado pela fonte" em vez de um "R$ 0,00" silencioso.

| Serviço | URL |
|---|---|
| Painel de monitoramento (home) | `http://localhost:8081` |
| Mapa de obras | `http://localhost:8081/mapa.html` |
| API do mapa (PostgREST) | `http://localhost:3001` |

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
        BZ -->|"SQL: -&gt;&gt;, jsonb_array_elements<br/>cast estrito, higienização<br/>+ filtro Nordeste (silver.is_nordeste)"| SV
        SV -->|"dbt run + dbt test<br/>dbt snapshot (SCD2)"| GD
    end

    SEED[("seed/*.dump<br/>Silver+Gold pré-ingeridos")] -.->|"db-seed (1x, idempotente)"| pg

    subgraph orch["Orquestração"]
        AF["Apache Airflow<br/>+ Cosmos"]
    end

    subgraph bi["BI"]
        MB["Metabase<br/>storytelling analítico"]
    end

    subgraph web["Front-end (web/)"]
        PGRST["PostgREST<br/>REST sobre a Gold"]
        SITE["Mapa + Painel<br/>HTML/CSS/JS puro"]
    end

    API --> PY --> BZ
    AF -.->|"orquestra cada etapa"| ingest
    AF -.->|"tarefas granulares por model/teste"| pg
    AF -.->|"botão Atualizar dados<br/>(API REST + CORS)"| SITE
    GD --> MB --> SITE
    GD --> PGRST --> SITE

    style BZ fill:#cd7f32,color:#fff
    style SV fill:#b0b0b0,color:#000
    style GD fill:#d4af37,color:#000
```

Toda a stack roda em containers Docker numa rede *bridge* única (`docker-compose.yml`), com um único Postgres hospedando três bases lógicas separadas: o Data Warehouse (`obrasgov`), os metadados do Airflow (`airflow`) e os do Metabase (`metabase`). Serviços *one-shot* (`db-seed`, `postgrest-setup`, `metabase-provision`) preparam dados/permissões/dashboards na subida e depois saem — não ficam residentes.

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

Sobre essas seis tabelas, oito **marts de apresentação** alimentam diretamente o Metabase: os quatro originais (`mart_risco_execucao`, `mart_pareto_motivos_paralisacao`, `mart_capital_congelado`, `mart_distribuicao_geografica`) e mais quatro da Etapa 03 — `mart_visao_geral_nordeste` (KPIs agregados), `mart_distribuicao_por_eixo` (investimento por categoria), `mart_execucao_financeira_mensal` (série temporal) e `mart_obras_vigencia` (vigência/progresso, consumido pelo front-end via PostgREST, não pelo Metabase). Mais dois marts de grão geográfico (`mart_mapa_obras`, um pin por ponto de obra; `mart_mapa_obras_resumo`, um pin representativo por projeto) alimentam o mapa via PostgREST — as coordenadas vêm do WKT em `pin` (`silver.projeto_pin`), não das colunas dedicadas `latitude`/`longitude` (ver achado de qualidade abaixo).

`valor_previsto` em todos esses marts vem de `int_investimento_previsto_projeto` (Etapa 04) — agregação de `silver.projeto_investimento_previsto`, o valor que a própria API declara em `investimentos_previstos`. Antes disso, `valor_previsto` era calculado somando só `EMPENHO`+`CONTRATO`, o que zerava qualquer obra sem lançamento financeiro ainda (ver achado de qualidade abaixo). `valor_executado` continua vindo de empenho pago/contrato acumulado, única fonte real de execução.

**Qualidade (dbt)**: 52 testes automatizados — `unique`/`not_null` em todas as PKs e surrogate keys, `relationships` entre as fatos e suas dimensões, `accepted_values` no campo `situacao` (`Cadastrada`, `Em execução`, `Paralisada`, `Concluída`, `Cancelada`, `Inacabada` — os únicos valores observados numa amostragem de 5 mil projetos reais). Histórico de mudanças de status via `dbt snapshot` (SCD Type 2) em `snap_projeto_situacao`.

## Dashboards de storytelling analítico

A escolha do Metabase é deliberadamente uma demonstração de como os mesmos dados da camada Gold podem ser explorados com uma ferramenta de BI popular de mercado — não a única via de consumo do projeto (ver front-end próprio acima). Provisionados via API (`metabase/provision_dashboards.py`, idempotente — `make metabase-provision`), com dados reais de produção (escopo Nordeste):

1. **Visão geral** — KPIs de obras/investimento/execução (renderizados nativamente no front-end, não em iframe) e donut de distribuição por eixo de investimento (Social 46%, Econômico 38%, Administrativo 8%, Não informado 7%, Militar <1%).
2. **Execução financeira mensal** — linha planejado x executado por mês, nos lançamentos com data conhecida.
3. **Risco de gestão** — dispersão execução financeira × física por projeto. Isola o quadrante de risco: dinheiro empenhado/contratado sem obra física correspondente andando.
4. **Pareto de paralisações + capital congelado** — motivos de paralisação ranqueados e o KPI de capital comprometido e não executado represado nesses projetos: **R$ 73,9 milhões em 353 obras** (escopo Nordeste).
5. **Mapa coroplético por UF** — distribuição geográfica do investimento previsto entre as 9 UFs do Nordeste, com filtro por ano de cadastro do projeto. Usa um GeoJSON customizado dos estados brasileiros (o Metabase só traz EUA/mundo por padrão).
6. **Vigência e Progresso** — tabela com barra de progresso (front-end, não Metabase — ver seção de front-end).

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
git clone https://github.com/DevJohnL/brain-works-gov.git

cd brain-works-gov

cp .env.example .env        # ajuste os valores se quiser (senhas, chaves, etc.)
docker compose up -d --build                     # sobe TUDO — Postgres já com dados, Airflow, Metabase, PostgREST, front-end
```

  `docker compose up -d --build` já traz o Data Warehouse **pré-carregado** via `seed/obrasgov_silver_gold.dump` (serviço `db-seed`, idempotente — só restaura se as tabelas estiverem vazias), provisiona os dashboards do Metabase (`metabase-provision`) e libera o acesso somente-leitura do PostgREST (`postgrest-setup`). Não é preciso esperar a ingestão real (~40 min pelo rate limit da API pública) para ver o mapa e o painel funcionando.

| Serviço | URL | Credenciais |
|---|---|---|
| **Painel de monitoramento** (home) | `http://localhost:8081` | — |
| **Mapa de obras** | `http://localhost:8081/mapa.html` | — |
| Airflow | `http://localhost:8080` | `AIRFLOW_ADMIN_*` no `.env` |
| Metabase | `http://localhost:3000` | `METABASE_ADMIN_*` no `.env` |
| PostgREST (API do mapa) | `http://localhost:3001` | somente leitura, sem auth |

Para ver a ingestão real rodando, clique em **"Atualizar dados"** no site (ou dispare manualmente pelo Airflow) — a DAG `obrasgov_pipeline` também está agendada para rodar diariamente por conta própria. O mapa e o painel continuam de pé com os dados do seed enquanto isso.

Comandos para rodar cada etapa do pipeline de dados isoladamente (fora do Airflow, útil em desenvolvimento):

```bash
make ingest              # docker compose run --rm airflow-scheduler python -m ingestion (Bronze; ~15-20 min pelo rate limit)
make silver              # docker compose exec -T postgres psql ... < sql/silver/{001,002}_*.sql (Bronze -> Silver)
make dbt-deps            # docker compose run --rm airflow-scheduler ... dbt deps (packages do dbt_utils)
make dbt-run             # docker compose run --rm airflow-scheduler ... dbt run (Silver -> Gold)
make dbt-test            # docker compose run --rm airflow-scheduler ... dbt test (52 testes de qualidade)
make dbt-snapshot        # docker compose run --rm airflow-scheduler ... dbt snapshot (captura o SCD2 de situação)
make metabase-provision  # python metabase/provision_dashboards.py — roda no host, fora do compose (reprovisiona dashboards, se preciso)
make seed-dump           # docker compose exec -T postgres pg_dump ... + docker compose cp (regenera seed/obrasgov_silver_gold.dump)
```

Outros targets úteis: `make psql` (shell no Data Warehouse), `make dbt-docs` (documentação navegável do dbt), `make logs`, `make down`, `make clean` (derruba containers **e** volumes).

## Estrutura do repositório

```
ingestion/              # ELT em Python: HTTP client c/ backoff, paginação, batch insert
sql/bronze/              # DDL da camada Bronze (JSONB raw + auditoria)
sql/silver/              # DDL + transform Bronze -> Silver (flatten, cast, dedup, higienização)
dbt/brain_works_gov/
  models/staging/        # passthrough 1:1 sobre a Silver
  models/intermediate/    # regras de grão (dedup, união de organizações)
  models/marts/gold/       # Star Schema (dims + fatos) + marts de apresentação + marts de mapa
  snapshots/                # SCD2 de situação do projeto
airflow/dags/              # DAG obrasgov_pipeline (Cosmos)
metabase/                  # provisionamento do dashboard via API (dashboard + public sharing)
web/                       # front-end estático — mapa (Leaflet) + painel (embeds Metabase)
seed/                      # dump pré-ingerido (Silver+Gold+Snapshots) restaurado no primeiro up
docker/postgres/            # scripts dos serviços one-shot (seed, permissões do PostgREST)
docker-compose.yml, Makefile
```

## Qualidade de dados e decisões de engenharia

Alguns achados reais ao validar o pipeline contra a API em produção (não hipotéticos — encontrados rodando com dados de verdade):

- **Coordenadas corrompidas na origem**: alguns `pins` de projeto vêm com `latitude`/`longitude` truncadas ou em UTM (metros) em vez de graus decimais. A Silver descarta para `NULL` qualquer valor fora do intervalo geográfico válido em vez de estourar o cast estrito.
- **Colunas `latitude`/`longitude` de `projeto_pin` são não-confiáveis**: em 193.705 de 193.709 pins (99,998%), a API devolve o mesmo valor absoluto nos dois campos dedicados, com o sinal da longitude invertido — ou seja, a coluna `longitude` não é longitude nenhuma. As coordenadas corretas só existem no texto WKT do campo `pin` (`POINT(lon lat)`, às vezes com espaço, às vezes sem). `stg_projeto_pin` (dbt) ignora as colunas dedicadas e faz o parse do WKT via regex — usado pelo mapa do front-end. O bounding-box plausível era um único retângulo para todo o Nordeste (`lat -19..2`, `lon -49..-32`), o que necessariamente incluía uma faixa larga de oceano Atlântico a leste da costa irregular da região — coordenadas corrompidas que caíam dentro do retângulo mas fora da costa real ainda apareciam plotadas no mar. Corrigido substituindo o retângulo único por um bounding-box **por UF** (seed `uf_bounding_box.csv`, join por `projeto.uf_principal` em `mart_mapa_obras`), bem mais justo ao território de cada estado — validado que **160 pins** que passavam no retângulo regional único (majoritariamente no Atlântico, a leste da costa) são descartados pelo bbox por UF, mais estreito.
- **`plano_interno` do empenho** excede o tamanho inicialmente estimado (`VARCHAR(50)` → `VARCHAR(100)`).
- **Capital congelado**: `valor_acumulado_contrato` frequentemente supera o valor original do contrato (aditivos elevam o executado acima do previsto). Sem piso em zero por lançamento, a sobre-execução em alguns contratos compensaria artificialmente o capital represado em outros, chegando a inverter o sinal do KPI.
- **Período do mapa geográfico**: apenas ~13% dos empenhos têm `data_emissao` preenchida na API. O mart de distribuição geográfica usa `ano_cadastro` do projeto (100% de cobertura) em vez da data do lançamento financeiro. Pela mesma razão, `mart_execucao_financeira_mensal` (Etapa 03) cobre só os ~17% de lançamentos com `dt_movimento` conhecido — cobertura de `data_emissao` em empenho é de só ~11%, quase total em contrato.
- **`valor_acumulado_contrato` com outliers extremos**: um contrato chegou a acumular R$ 171 bilhões contra R$ 1,17 bilhão de valor global (aditivo mal registrado na origem). Sem piso por lançamento, `mart_visao_geral_nordeste.valor_total_executado` saía 13x maior que o previsto (R$ 1,3 trilhão) — corrigido com `LEAST(executado, valor_principal)` por lançamento, mesmo padrão já usado em `mart_capital_congelado`.
- **Datas-sentinela em `dt_final_prevista`**: 6 de 26.433 obras tinham datas fora de qualquer intervalo plausível (`1900-01-01`, e um caso em `2115`), inflando `dias_de_atraso_projetado` para até 46 mil dias — apareceriam como as primeiras linhas ao ordenar a tabela de Vigência e Progresso por "maior atraso". `mart_obras_vigencia` filtra para o intervalo `[2000-01-01, 2035-01-01]`.
- **Dependências do Airflow x dbt**: o *constraints file* oficial do Airflow é obrigatório ao instalar dbt-core/Cosmos por cima da imagem base — sem ele, o resolver do pip trava em *ResolutionTooDeep*. Isso também fixa a versão real do dbt-core (1.8.x) mais atrás da mais recente, o que exigiu compatibilizar a sintaxe dos testes genéricos no `schema.yml`.
- **Tabela `silver.projeto_investimento_previsto` órfã (Etapa 04)**: essa tabela é carregada pelo SQL da Silver desde a Etapa 01 (a partir de `investimentos_previstos` da API, R$ 424,4 bi reais em 45.678 projetos no Nordeste) mas nunca foi lida por nenhum model dbt — não estava nem declarada em `_sources.yml`. Os marts calculavam `valor_previsto` só a partir de empenho+contrato, o que deixava **68,9% das obras (18.206 de 26.422) com previsto = 0** sempre que ainda não tinham nenhum lançamento financeiro. Corrigido habilitando a tabela (`stg_projeto_investimento_previsto` + `int_investimento_previsto_projeto`) como fonte de `valor_previsto` em todos os marts afetados — zeros caíram para **7** (0,03%), todos com uma linha na fonte cujo valor é literalmente 0 (aviso de inconsistência mostrado na UI para esses casos).
- **Pins fora do Brasil no mapa (Europa/África)**: confirmado lendo o WKT bruto (`POINT(2.1160126 41.3991925)` = Barcelona) que a própria API do Obrasgov.br manda essas coordenadas erradas — não é bug de parse do pipeline. Corrigido com um bounding-box de plausibilidade geográfica por UF em `mart_mapa_obras.sql` (ver achado acima), aplicado *antes* do `distinct on` que escolhe o pin representativo de cada projeto em `mart_mapa_obras_resumo` (sem isso, um projeto com pins majoritariamente errados podia ter o único pin válido descartado pelo dedup arbitrário).
- **`valor_executado = 0` em obras com avanço físico real — gap de cobertura na origem, não bug de join**: investigado com dados reais (18.836 obras "Concluída" ou com ≥50% de execução física). **71% (13.421) não têm nenhuma linha em `/empenho` ou `/contrato` — confirmado já na Silver** (`silver.empenho`/`silver.contrato` cobrem só 16.892 e 1.197 dos 45.678 projetos, respectivamente): a API do Obrasgov não devolve nenhum lançamento financeiro para a maioria dos projetos, mesmo com execução física avançada. Não é um bug de `JOIN` do pipeline — não há dado a juntar. Outros **25% (4.782)** têm empenho/contrato registrado mas com todos os campos de valor executado (`pago`, `liquidado`, `valor_acumulado_contrato`, `valor_utilizado_pi_contrato`, `valor_incluido_contrato`) nulos/zerados na origem — plausivelmente um estado real do ciclo orçamentário (verba empenhada mas ainda não liquidada/paga). Só **3% (633)** de fato tinham valor executado maior que zero. Ação tomada: centralizado um fallback em cascata em `fct_execucao_financeira.valor_executado_bruto` (empenho: `pago` → `liquidado`; contrato: `valor_acumulado_contrato` → `valor_utilizado_pi_contrato` → `valor_incluido_contrato`) para não repetir a lógica em 3 marts e capturar os poucos casos onde só um campo alternativo está preenchido — na prática moveu 0 registros porque os campos de fallback estão altamente correlacionados com os primários (quando um é nulo, o outro também costuma ser). O KPI honesto aqui não é "consertar o zero", e sim expor o gap: um teste dbt (`assert_valor_executado_nao_zerado_em_obras_avancadas`, severidade *warn*) sinaliza continuamente essas obras para acompanhamento, em vez de mascará-las com `COALESCE(...,0)` silencioso.
- **Achado de performance — view recalculando regex a cada predicado**: `stg_projeto_pin` era uma *view* que fazia o parse do WKT via `regexp_match()`; como o Postgres não faz eliminação de subexpressão entre predicados quando a view é *inlined*, cada referência a `latitude`/`longitude` no `WHERE` de `mart_mapa_obras` recalculava o regex do zero. Ao adicionar mais 4 predicados de bounding-box (achado anterior), o rebuild que levava ~70s passou a levar 10-17+ minutos. Corrigido materializando `stg_projeto_pin` como **tabela física** em vez de view — o parse roda uma única vez. Resultado: rebuild de `mart_mapa_obras`+`mart_mapa_obras_resumo` caiu de 17+ minutos para **2,4 segundos**.
- **Filtro de período usava a data errada**: `silver.is_periodo_valido` (2023–2026) existia desde as primeiras etapas mas era aplicado sobre `dt_cadastro` — a data em que o registro entrou no sistema, não a data de início real da obra. Como o interesse analítico do projeto é a janela de execução das obras (não o momento burocrático de cadastro), o filtro foi corrigido para usar `dt_inicial_prevista` nos 4 pontos de entrada da Silver — mesma função, campo diferente.
- **Credencial do Airflow exposta conscientemente no JS do cliente**: o botão "Atualizar dados" chama a API REST do Airflow direto do browser, o que exige que `web/js/app-config.js`/`config.js` carreguem usuário e senha do usuário `web_trigger` (role `Op`, sem acesso de Admin) no cliente. É uma decisão consciente para a demo — essa credencial é restrita a disparar uma única DAG, nunca o usuário Admin — e não uma falha esquecida. Em produção real, essa chamada iria por um proxy backend que guarda a credencial no servidor, nunca no browser.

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
| 10 | Airflow — API REST + CORS | ✅ |
| 11 | Modelagem Gold de geolocalização | ✅ |
| 12 | Seed de dados pré-ingeridos | ✅ |
| 13 | Serviço PostgREST | ✅ |
| 14 | Metabase — Public Sharing | ✅ |
| 15 | Front-end — Mapa interativo | ✅ |
| 16 | Front-end — Painel de Monitoramento | ✅ |
| 17 | Front-end — Botão de atualização de dados | ✅ |
| 18 | Docker Compose — integração final | ✅ |
| 19 | README.md — Etapa 02 | ✅ |
| 20 | Silver — filtro região Nordeste | ✅ |
| 21 | dbt Gold — rebuild Nordeste-only | ✅ |
| 22 | Novos marts — Visão Geral + Distribuição por Eixo | ✅ |
| 23 | Novo mart — Execução Financeira Mensal | ✅ |
| 24 | Novo mart — Vigência e Progresso das obras | ✅ |
| 25 | Metabase — novos cards + reprovisionamento | ✅ |
| 26 | Front-end — restyle visual GovHub | ✅ |
| 27 | Front-end — Painel de Monitoramento expandido | ✅ |
| 28 | Seed + PostgREST — atualização Nordeste-only | ✅ |
| 29 | README.md — Etapa 03 | ✅ |
| 30 | Habilitar `projeto_investimento_previsto` no dbt | ✅ |
| 31 | Corrigir `valor_previsto` nos marts afetados | ✅ |
| 32 | Filtro de plausibilidade geográfica no mapa | ✅ |
| 33 | UI — aviso de inconsistência da fonte | ✅ |
| 34 | Painel de monitoramento — títulos-pergunta por seção | ✅ |
| 35 | Seed + validação end-to-end | ✅ |
| 36 | README.md — Etapa 04 | ✅ |

