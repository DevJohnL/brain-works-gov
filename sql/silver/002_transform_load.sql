
TRUNCATE TABLE
    silver.projeto_investimento,
    silver.projeto_executor,
    silver.projeto_repassador,
    silver.projeto_tomador,
    silver.projeto_investimento_previsto,
    silver.projeto_ppa,
    silver.projeto_eixo,
    silver.projeto_pin,
    silver.projeto_area_restricao,
    silver.projeto_foto,
    silver.execucao_fisica,
    silver.execucao_fisica_indicativo,
    silver.execucao_fisica_motivo,
    silver.empenho,
    silver.contrato;


WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload, batch_id, extracted_at
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_investimento (
    id_projeto_investimento, projeto_estruturante, nome, cep, endereco, descricao,
    funcao_social, meta_global, dt_inicial_prevista, dt_final_prevista, dt_cadastro,
    ano_cadastro, natureza_intervencao, id_natureza_intervencao, especie_intervencao,
    id_especie_intervencao, situacao, uf_principal, organizacao_resp, cnpj_organizacao_resp,
    populacao_beneficiada, desc_populacao_beneficiada, qtd_empregos_gerados, ind_bim,
    dt_inicial_efetiva, dt_final_efetiva, obs_pertinentes_intervencao, sistema_resp,
    possui_estudo_viabilidade, batch_id, extracted_at
)
SELECT
    raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(raw_payload ->> 'projeto_estruturante'),
    silver.clean_text(raw_payload ->> 'desc_nome'),
    silver.only_digits(raw_payload ->> 'nr_cep'),
    silver.clean_text(raw_payload ->> 'desc_endereco'),
    silver.clean_text(raw_payload ->> 'desc_projeto'),
    silver.clean_text(raw_payload ->> 'desc_funcao_social'),
    silver.clean_text(raw_payload ->> 'desc_meta_global'),
    NULLIF(raw_payload ->> 'dt_inicial_prevista', '')::DATE,
    NULLIF(raw_payload ->> 'dt_final_prevista', '')::DATE,
    NULLIF(raw_payload ->> 'dt_cadastro', '')::DATE,
    NULLIF(raw_payload ->> 'ano_cadastro', '')::SMALLINT,
    silver.clean_text(raw_payload ->> 'natureza_intervencao'),
    NULLIF(raw_payload ->> 'id_natureza_intervencao', '')::INTEGER,
    silver.clean_text(raw_payload ->> 'especie_intervencao'),
    NULLIF(raw_payload ->> 'id_especie_intervencao', '')::INTEGER,
    silver.clean_text(raw_payload ->> 'situacao'),
    UPPER(silver.clean_text(raw_payload ->> 'uf_principal')),
    silver.clean_text(raw_payload ->> 'organizacao_resp'),
    silver.only_digits(raw_payload ->> 'cnpj_organizacao_resp'),
    NULLIF(raw_payload ->> 'populacao_beneficiada', '')::INTEGER,
    silver.clean_text(raw_payload ->> 'desc_populacao_beneficiada'),
    NULLIF(raw_payload ->> 'qtd_empregos_gerados', '')::INTEGER,
    NULLIF(raw_payload ->> 'ind_bim', '')::SMALLINT,
    NULLIF(raw_payload ->> 'dt_inicial_efetiva', '')::DATE,
    NULLIF(raw_payload ->> 'dt_final_efetiva', '')::DATE,
    silver.clean_text(raw_payload ->> 'obs_pertinentes_intervencao'),
    silver.clean_text(raw_payload ->> 'sistema_resp'),
    silver.clean_text(raw_payload ->> 'possui_estudo_viabilidade'),
    batch_id,
    extracted_at
FROM latest_projeto;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_executor (id_projeto_investimento, organizacao_executor, cnpj_executor)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'organizacao_executor'),
    silver.only_digits(elem ->> 'cnpj_executor')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'executores', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_repassador (id_projeto_investimento, organizacao_repassador, cnpj_repassador)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'organizacao_repassador'),
    silver.only_digits(elem ->> 'cnpj_repassador')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'repassadores', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_tomador (id_projeto_investimento, organizacao_tomador, cnpj_tomador)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'organizacao_tomador'),
    silver.only_digits(elem ->> 'cnpj_tomador')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'tomadores', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_investimento_previsto (id_projeto_investimento, vl_investimento_previsto, desc_nome_fonte_recurso)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    NULLIF(elem ->> 'vl_investimento_previsto', '')::NUMERIC(18, 2),
    silver.clean_text(elem ->> 'desc_nome_fonte_recurso')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'investimentos_previstos', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_ppa (id_projeto_investimento, tipo_ppa, desc_ppa)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'tipo_ppa'),
    silver.clean_text(elem ->> 'desc_ppa')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'ppas', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_eixo (id_projeto_investimento, id_eixo, eixo, id_tipo, tipo, id_subtipo, subtipo)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    NULLIF(elem ->> 'id_eixo', '')::INTEGER,
    silver.clean_text(elem ->> 'eixo'),
    NULLIF(elem ->> 'id_tipo', '')::INTEGER,
    silver.clean_text(elem ->> 'tipo'),
    NULLIF(elem ->> 'id_subtipo', '')::INTEGER,
    silver.clean_text(elem ->> 'subtipo')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'eixos_tipos', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_pin (id_projeto_investimento, pin, latitude, longitude)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'pin'),
    CASE WHEN ABS(silver.safe_numeric(elem ->> 'latitude')) <= 90
        THEN silver.safe_numeric(elem ->> 'latitude')::NUMERIC(10, 6) END,
    CASE WHEN ABS(silver.safe_numeric(elem ->> 'longitude')) <= 180
        THEN silver.safe_numeric(elem ->> 'longitude')::NUMERIC(10, 6) END
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'pins', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_area_restricao (id_projeto_investimento, area_restricao)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'area_restricao')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'areas_restricao', '[]'::jsonb)) AS elem;

WITH latest_projeto AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_projeto_investimento')
        raw_payload
    FROM bronze.projeto_investimento
    WHERE raw_payload ->> 'id_projeto_investimento' IS NOT NULL
        AND silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
    ORDER BY raw_payload ->> 'id_projeto_investimento', extracted_at DESC
)
INSERT INTO silver.projeto_foto (id_projeto_investimento, ind_foto)
SELECT
    lp.raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(elem ->> 'ind_foto')
FROM latest_projeto lp
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(lp.raw_payload -> 'fotos', '[]'::jsonb)) AS elem;


WITH latest_execucao AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_execucao_fisica')
        raw_payload, batch_id, extracted_at
    FROM bronze.execucao_fisica
    WHERE raw_payload ->> 'id_execucao_fisica' IS NOT NULL
        AND raw_payload ->> 'id_projeto_investimento' IN (
            SELECT raw_payload ->> 'id_projeto_investimento' FROM bronze.projeto_investimento
            WHERE silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
        )
    ORDER BY raw_payload ->> 'id_execucao_fisica', extracted_at DESC
)
INSERT INTO silver.execucao_fisica (
    id_execucao_fisica, id_projeto_investimento, percentual_execucao_fisica,
    dt_inicial_execucao, dt_final_execucao, tipo_instrumento, tipo_forma_execucao,
    dt_criacao_instrumento, dt_cadastro_execucao, dt_atualizacao_execucao,
    batch_id, extracted_at
)
SELECT
    (raw_payload ->> 'id_execucao_fisica')::INTEGER,
    raw_payload ->> 'id_projeto_investimento',
    NULLIF(raw_payload ->> 'percentual_execucao_fisica', '')::NUMERIC(5, 2),
    NULLIF(raw_payload ->> 'dt_inicial_execucao', '')::DATE,
    NULLIF(raw_payload ->> 'dt_final_execucao', '')::DATE,
    silver.clean_text(raw_payload ->> 'tipo_instrumento'),
    silver.clean_text(raw_payload ->> 'tipo_forma_execucao'),
    NULLIF(raw_payload ->> 'dt_criacao_instrumento', '')::DATE,
    NULLIF(raw_payload ->> 'dt_cadastro_execucao', '')::TIMESTAMP,
    NULLIF(raw_payload ->> 'dt_atualizacao_execucao', '')::TIMESTAMP,
    batch_id,
    extracted_at
FROM latest_execucao;

WITH latest_execucao AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_execucao_fisica')
        raw_payload
    FROM bronze.execucao_fisica
    WHERE raw_payload ->> 'id_execucao_fisica' IS NOT NULL
        AND raw_payload ->> 'id_projeto_investimento' IN (
            SELECT raw_payload ->> 'id_projeto_investimento' FROM bronze.projeto_investimento
            WHERE silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
        )
    ORDER BY raw_payload ->> 'id_execucao_fisica', extracted_at DESC
)
INSERT INTO silver.execucao_fisica_indicativo (id_execucao_fisica, id_indicativo, descricao_indicativo)
SELECT
    (le.raw_payload ->> 'id_execucao_fisica')::INTEGER,
    NULLIF(elem ->> 'id_indicativo', '')::INTEGER,
    silver.clean_text(elem ->> 'descricao_indicativo')
FROM latest_execucao le
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(le.raw_payload -> 'indicativos', '[]'::jsonb)) AS elem;

WITH latest_execucao AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_execucao_fisica')
        raw_payload
    FROM bronze.execucao_fisica
    WHERE raw_payload ->> 'id_execucao_fisica' IS NOT NULL
        AND raw_payload ->> 'id_projeto_investimento' IN (
            SELECT raw_payload ->> 'id_projeto_investimento' FROM bronze.projeto_investimento
            WHERE silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
        )
    ORDER BY raw_payload ->> 'id_execucao_fisica', extracted_at DESC
)
INSERT INTO silver.execucao_fisica_motivo (id_execucao_fisica, id_motivo, descricao_motivo)
SELECT
    (le.raw_payload ->> 'id_execucao_fisica')::INTEGER,
    NULLIF(elem ->> 'id_motivo', '')::INTEGER,
    silver.clean_text(elem ->> 'descricao_motivo')
FROM latest_execucao le
CROSS JOIN LATERAL jsonb_array_elements(COALESCE(le.raw_payload -> 'motivos', '[]'::jsonb)) AS elem;


WITH latest_empenho AS (
    SELECT DISTINCT ON (
        raw_payload ->> 'ug_emitente', raw_payload ->> 'nr_empenho', raw_payload ->> 'id_projeto_investimento'
    )
        raw_payload, batch_id, extracted_at
    FROM bronze.empenho
    WHERE raw_payload ->> 'nr_empenho' IS NOT NULL
        AND raw_payload ->> 'id_projeto_investimento' IN (
            SELECT raw_payload ->> 'id_projeto_investimento' FROM bronze.projeto_investimento
            WHERE silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
        )
    ORDER BY
        raw_payload ->> 'ug_emitente', raw_payload ->> 'nr_empenho', raw_payload ->> 'id_projeto_investimento',
        extracted_at DESC
)
INSERT INTO silver.empenho (
    id_projeto_investimento, ug_emitente, nr_empenho, programa_trabalho, programa_trabalho_resumido,
    plano_interno, fonte, natureza_despesa, valor_empenho, sistema_origem_empenho, bd_origem_empenho,
    id_minuta, organizacao_empenho, data_emissao, nome_situacao_minuta, unidade_orcamentaria,
    resultado_primario, acao_orcamentaria, codigo_autor_emenda, credor, aliquidar, liquidado, pago,
    rpinscrito, rpaliquidar, rpaliquidado, rppago, descricao_empenho, batch_id, extracted_at
)
SELECT
    raw_payload ->> 'id_projeto_investimento',
    NULLIF(raw_payload ->> 'ug_emitente', '')::INTEGER,
    silver.clean_text(raw_payload ->> 'nr_empenho'),
    silver.clean_text(raw_payload ->> 'programa_trabalho'),
    silver.clean_text(raw_payload ->> 'programa_trabalho_resumido'),
    silver.clean_text(raw_payload ->> 'plano_interno'),
    silver.clean_text(raw_payload ->> 'fonte'),
    NULLIF(raw_payload ->> 'natureza_despesa', '')::INTEGER,
    NULLIF(raw_payload ->> 'valor_empenho', '')::NUMERIC(18, 2),
    silver.clean_text(raw_payload ->> 'sistema_origem_empenho'),
    silver.clean_text(raw_payload ->> 'bd_origem_empenho'),
    silver.clean_text(raw_payload ->> 'id_minuta'),
    silver.clean_text(raw_payload ->> 'organizacao_empenho'),
    NULLIF(raw_payload ->> 'data_emissao', '')::DATE,
    silver.clean_text(raw_payload ->> 'nome_situacao_minuta'),
    silver.clean_text(raw_payload ->> 'unidade_orcamentaria'),
    silver.clean_text(raw_payload ->> 'resultado_primario'),
    silver.clean_text(raw_payload ->> 'acao_orcamentaria'),
    silver.clean_text(raw_payload ->> 'codigo_autor_emenda'),
    silver.clean_text(raw_payload ->> 'credor'),
    NULLIF(raw_payload ->> 'aliquidar', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'liquidado', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'pago', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'rpinscrito', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'rpaliquidar', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'rpaliquidado', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'rppago', '')::NUMERIC(18, 2),
    silver.clean_text(raw_payload ->> 'descricao_empenho'),
    batch_id,
    extracted_at
FROM latest_empenho
ON CONFLICT (ug_emitente, nr_empenho, id_projeto_investimento) DO NOTHING;


WITH latest_contrato AS (
    SELECT DISTINCT ON (raw_payload ->> 'id_contrato')
        raw_payload, batch_id, extracted_at
    FROM bronze.contrato
    WHERE raw_payload ->> 'id_contrato' IS NOT NULL
        AND raw_payload ->> 'id_projeto_investimento' IN (
            SELECT raw_payload ->> 'id_projeto_investimento' FROM bronze.projeto_investimento
            WHERE silver.is_nordeste(raw_payload ->> 'uf_principal')
            AND silver.is_periodo_valido(raw_payload ->> 'dt_inicial_prevista')
        )
    ORDER BY raw_payload ->> 'id_contrato', extracted_at DESC
)
INSERT INTO silver.contrato (
    id_contrato, id_projeto_investimento, numero_contrato, vigencia_inicio_contrato,
    vigencia_fim_contrato, data_assinatura_contrato, data_publicacao_contrato, modalidade_contrato,
    objeto_contrato, processo, receita_despesa_contrato, orgao_contrato, cnpj_fornecedor_contrato,
    fornecedor_contrato, categoria_contrato, licitacao_numero, situacao_contrato, link_transparencia,
    valor_global_contrato, valor_acumulado_contrato, valor_utilizado_pi_contrato, valor_incluido_contrato,
    batch_id, extracted_at
)
SELECT
    (raw_payload ->> 'id_contrato')::INTEGER,
    raw_payload ->> 'id_projeto_investimento',
    silver.clean_text(raw_payload ->> 'numero_contrato'),
    NULLIF(raw_payload ->> 'vigencia_inicio_contrato', '')::DATE,
    NULLIF(raw_payload ->> 'vigencia_fim_contrato', '')::DATE,
    NULLIF(raw_payload ->> 'data_assinatura_contrato', '')::DATE,
    NULLIF(raw_payload ->> 'data_publicacao_contrato', '')::DATE,
    silver.clean_text(raw_payload ->> 'modalidade_contrato'),
    silver.clean_text(raw_payload ->> 'objeto_contrato'),
    silver.clean_text(raw_payload ->> 'processo'),
    silver.clean_text(raw_payload ->> 'receita_despesa_contrato'),
    silver.clean_text(raw_payload ->> 'orgao_contrato'),
    silver.only_digits(raw_payload ->> 'cnpj_fornecedor_contrato'),
    silver.clean_text(raw_payload ->> 'fornecedor_contrato'),
    silver.clean_text(raw_payload ->> 'categoria_contrato'),
    silver.clean_text(raw_payload ->> 'licitacao_numero'),
    silver.clean_text(raw_payload ->> 'situacao_contrato'),
    silver.clean_text(raw_payload ->> 'link_transparencia'),
    NULLIF(raw_payload ->> 'valor_global_contrato', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'valor_acumulado_contrato', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'valor_utilizado_pi_contrato', '')::NUMERIC(18, 2),
    NULLIF(raw_payload ->> 'valor_incluido_contrato', '')::NUMERIC(18, 2),
    batch_id,
    extracted_at
FROM latest_contrato;
