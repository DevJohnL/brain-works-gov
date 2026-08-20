# CLAUDE.md

Este arquivo orienta o Claude Code (e qualquer sessão futura de trabalho) neste repositório.

## Visão do projeto

O **Brain Works Gov** é um pipeline analítico de ponta a ponta sobre os dados abertos do **Obrasgov.br** (Cadastro Integrado de Projetos de Investimentos, Decreto nº 10.496/2020). A ingestão é feita em **Python** sob o paradigma **ELT** a partir da nova API pública (`api-publica.obrasgov.gestao.gov.br/obras`, OpenAPI 3.1 — o ambiente legado é descontinuado em 31/08/2026). Os dados fluem para o **PostgreSQL** estruturado em **Arquitetura Medalhão** (Bronze → Silver → Gold), com transformação e testes de qualidade em **dbt** (Star Schema de Kimball na camada Gold), orquestração via **Apache Airflow** (integrado ao dbt através do Cosmos) e consumo visual no **Metabase**. Tudo containerizado com **Docker / docker-compose**.

As fontes de verdade da arquitetura e das especificações técnicas são os documentos locais `arquitetura-dados-storytelling-analitico.MD` e `Spec-Driven-Design.md`, além do diagrama `image.png`. Esses três arquivos estão intencionalmente no `.gitignore` (são material de design interno, não devem ir para o GitHub), mas continuam existindo no disco e devem ser consultados como referência antes de qualquer decisão de arquitetura.

## Contrato real da API (validado em produção)

A spec `Spec-Driven-Design.md` menciona um único endpoint `/execucao-financeira` — isso **não existe** no ambiente novo. Validado ao vivo em 2026-08-19 contra `https://api-publica.obrasgov.gestao.gov.br/obras/openapi.json`, os endpoints reais são: `/projeto-investimento`, `/execucao-fisica`, `/empenho` (empenhos orçamentários), `/contrato` (contratos/aditivos — juntos formam a "execução financeira"), `/geometria`, `/historico-situacao-cancelada-paralisada`, `/estudo-viabilidade` e `/data-atualizacao` (não paginado). Paginação usa os query params `pagina` (1-indexed) e `tamanho_da_pagina` (máx. 200), com resposta no formato `{data, total_pages, total_items, page_number, page_size}`. `ingestion/endpoints.py` é a fonte de verdade viva desse contrato — sempre consultar/atualizar esse arquivo antes dos documentos de design ao modelar a camada Silver/Gold.

## Stack e convenções técnicas

- **Ingestão (Python)**: ELT puro — extrai o payload da API e carrega bruto, sem lógica de negócio na aplicação. Deve implementar exponential backoff (HTTP 429/503), respeitar o limite de ~60 req/min, paginação dinâmica e inserção em lote (batch inserts).
- **Idempotência obrigatória**: toda execução de ingestão e toda DAG do Airflow deve ser idempotente. Registros brutos levam metadados de auditoria (`batch_id`, `_extracted_at`); reexecuções não duplicam nem corrompem dados.
- **PostgreSQL — Camada Bronze**: raw layer, schema-on-read, usa `JSONB` nativo para tolerar evolução do schema da API.
- **PostgreSQL — Camada Silver**: dados relacionais tipados (extração via `->>`, `jsonb_array_elements`), cast estrito para `TIMESTAMP`/`DECIMAL`/`VARCHAR`, deduplicação pela atualização mais recente, higienização de strings.
- **dbt — Camada Gold**: Star Schema (Ralph Kimball). Dimensões: `dim_projeto`, `dim_orgao`, `dim_localidade`, `dim_tempo`. Fatos separados para evitar *fan trap*: `fct_execucao_financeira` (granularidade transacional financeira) e `fct_execucao_fisica` (granularidade de vistoria/medição) — nunca fundir as duas granularidades numa fato só.
- **Qualidade dbt**: `schema.yml` com testes `unique`/`not_null` em todas as PKs/surrogate keys, `relationships` entre fatos e dimensões, `accepted_values` no campo de situação da obra ("Em execução", "Concluída", "Paralisada", etc.). Histórico de mudanças de status via `dbt snapshots` (SCD Type 2). Documentação via `dbt docs generate`.
- **Orquestração (Airflow)**: DAGs usam Cosmos para mapear o grafo do dbt em tarefas granulares (não tratar `dbt run` como caixa-preta via BashOperator). Healthchecks/sensores garantem que o Postgres esteja pronto antes de qualquer tarefa dependente.
- **Infraestrutura (Docker)**: `docker-compose.yml` com bridge network, `depends_on` condicionado a healthchecks reais (não apenas ordem de start), bases/esquemas lógicos separados para Data Warehouse, metadados do Airflow e do Metabase. Um `Makefile` deve expor targets simples (`make up`, `make ingest`, `make dbt-run`, etc.) para operar tudo com um único comando.
- **Metabase**: dashboards de storytelling analítico, não tabelas cruas. Três eixos mínimos: (1) dispersão execução financeira vs. física para detectar risco de gestão, (2) Pareto de motivos de paralisação + KPI de capital congelado, (3) mapa coroplético de distribuição geográfica dos investimentos por período.

## Gestão de tarefas

O acompanhamento do projeto é feito em um **board Kanban no Notion** (via MCP `notion`), com colunas To Do / In Progress / Done. O trabalho deve ser sempre dividido em tarefas incrementais alinhadas às fases da arquitetura (ingestão, Bronze, Silver, Gold/dbt, qualidade, Airflow, Docker, Metabase, README) — evitar tentar implementar tudo de uma vez. Ao iniciar ou concluir uma tarefa, atualizar o status correspondente no Notion.

## Regra do README

O `README.md` deste repositório é a **vitrine técnica** do projeto (contexto de apresentação/avaliação técnica) e deve ser mantido sempre no mais alto padrão possível: claro, bem estruturado, com diagrama de arquitetura, instruções de execução (`make up` etc.), explicação do modelo dimensional e destaque do storytelling analítico dos dashboards. **Sempre que uma fase/funcionalidade relevante for concluída, o README deve ser revisado e atualizado** para refletir o estado real e mais impressionante possível do projeto — nunca deixá-lo desatualizado ou genérico.

## Documentos excluídos do versionamento

`arquitetura-dados-storytelling-analitico.MD`, `Spec-Driven-Design.md` e `image.png` estão no `.gitignore` de propósito. Continuam sendo a referência de design a ser consultada localmente, mas não devem ser commitados/enviados ao GitHub.
