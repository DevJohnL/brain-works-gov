CREATE SCHEMA IF NOT EXISTS silver;

CREATE OR REPLACE FUNCTION silver.clean_text(input TEXT)
RETURNS TEXT AS $$
    SELECT NULLIF(BTRIM(REGEXP_REPLACE(input, '\s+', ' ', 'g')), '');
$$ LANGUAGE sql IMMUTABLE;

CREATE OR REPLACE FUNCTION silver.only_digits(input TEXT)
RETURNS TEXT AS $$
    SELECT NULLIF(REGEXP_REPLACE(input, '\D', '', 'g'), '');
$$ LANGUAGE sql IMMUTABLE;

CREATE OR REPLACE FUNCTION silver.safe_numeric(input TEXT)
RETURNS NUMERIC AS $$
    SELECT CASE
        WHEN input IS NULL THEN NULL
        WHEN regexp_replace(input, '[^0-9.\-]', '', 'g') ~ '^-?[0-9]+(\.[0-9]+)?$'
            THEN regexp_replace(input, '[^0-9.\-]', '', 'g')::NUMERIC
        ELSE NULL
    END;
$$ LANGUAGE sql IMMUTABLE;

CREATE OR REPLACE FUNCTION silver.is_nordeste(uf TEXT)
RETURNS BOOLEAN AS $$
    SELECT UPPER(uf) IN ('AL', 'BA', 'CE', 'MA', 'PB', 'PE', 'PI', 'RN', 'SE');
$$ LANGUAGE sql IMMUTABLE;

CREATE OR REPLACE FUNCTION silver.is_periodo_valido(dt_cadastro TEXT)
RETURNS BOOLEAN AS $$
    SELECT NULLIF(dt_cadastro, '')::DATE BETWEEN '2023-01-01' AND '2026-12-31';
$$ LANGUAGE sql IMMUTABLE;


CREATE TABLE IF NOT EXISTS silver.projeto_investimento (
    id_projeto_investimento VARCHAR(30) PRIMARY KEY,
    projeto_estruturante VARCHAR(255),
    nome VARCHAR(500),
    cep VARCHAR(8),
    endereco VARCHAR(500),
    descricao TEXT,
    funcao_social TEXT,
    meta_global TEXT,
    dt_inicial_prevista DATE,
    dt_final_prevista DATE,
    dt_cadastro DATE,
    ano_cadastro SMALLINT,
    natureza_intervencao VARCHAR(255),
    id_natureza_intervencao INTEGER,
    especie_intervencao VARCHAR(255),
    id_especie_intervencao INTEGER,
    situacao VARCHAR(50),
    uf_principal VARCHAR(2),
    organizacao_resp VARCHAR(500),
    cnpj_organizacao_resp VARCHAR(14),
    populacao_beneficiada INTEGER,
    desc_populacao_beneficiada TEXT,
    qtd_empregos_gerados INTEGER,
    ind_bim SMALLINT,
    dt_inicial_efetiva DATE,
    dt_final_efetiva DATE,
    obs_pertinentes_intervencao TEXT,
    sistema_resp VARCHAR(255),
    possui_estudo_viabilidade VARCHAR(10),
    batch_id UUID NOT NULL,
    extracted_at TIMESTAMPTZ NOT NULL,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ix_silver_projeto_investimento_situacao ON silver.projeto_investimento (situacao);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_investimento_uf ON silver.projeto_investimento (uf_principal);


CREATE TABLE IF NOT EXISTS silver.projeto_executor (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    organizacao_executor VARCHAR(500),
    cnpj_executor VARCHAR(14)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_executor_projeto ON silver.projeto_executor (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_repassador (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    organizacao_repassador VARCHAR(500),
    cnpj_repassador VARCHAR(14)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_repassador_projeto ON silver.projeto_repassador (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_tomador (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    organizacao_tomador VARCHAR(500),
    cnpj_tomador VARCHAR(14)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_tomador_projeto ON silver.projeto_tomador (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_investimento_previsto (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    vl_investimento_previsto NUMERIC(18, 2),
    desc_nome_fonte_recurso VARCHAR(500)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_investimento_previsto_projeto ON silver.projeto_investimento_previsto (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_ppa (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    tipo_ppa VARCHAR(255),
    desc_ppa TEXT
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_ppa_projeto ON silver.projeto_ppa (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_eixo (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    id_eixo INTEGER,
    eixo VARCHAR(255),
    id_tipo INTEGER,
    tipo VARCHAR(255),
    id_subtipo INTEGER,
    subtipo VARCHAR(255)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_eixo_projeto ON silver.projeto_eixo (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_pin (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    pin VARCHAR(255),
    latitude NUMERIC(10, 6),
    longitude NUMERIC(10, 6)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_pin_projeto ON silver.projeto_pin (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_area_restricao (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    area_restricao VARCHAR(255)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_area_restricao_projeto ON silver.projeto_area_restricao (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.projeto_foto (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    ind_foto VARCHAR(10)
);
CREATE INDEX IF NOT EXISTS ix_silver_projeto_foto_projeto ON silver.projeto_foto (id_projeto_investimento);


CREATE TABLE IF NOT EXISTS silver.execucao_fisica (
    id_execucao_fisica INTEGER PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    percentual_execucao_fisica NUMERIC(5, 2),
    dt_inicial_execucao DATE,
    dt_final_execucao DATE,
    tipo_instrumento VARCHAR(255),
    tipo_forma_execucao VARCHAR(255),
    dt_criacao_instrumento DATE,
    dt_cadastro_execucao TIMESTAMP,
    dt_atualizacao_execucao TIMESTAMP,
    batch_id UUID NOT NULL,
    extracted_at TIMESTAMPTZ NOT NULL,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_silver_execucao_fisica_projeto ON silver.execucao_fisica (id_projeto_investimento);

CREATE TABLE IF NOT EXISTS silver.execucao_fisica_indicativo (
    id BIGSERIAL PRIMARY KEY,
    id_execucao_fisica INTEGER NOT NULL,
    id_indicativo INTEGER,
    descricao_indicativo VARCHAR(500)
);
CREATE INDEX IF NOT EXISTS ix_silver_execucao_fisica_indicativo_execucao ON silver.execucao_fisica_indicativo (id_execucao_fisica);

CREATE TABLE IF NOT EXISTS silver.execucao_fisica_motivo (
    id BIGSERIAL PRIMARY KEY,
    id_execucao_fisica INTEGER NOT NULL,
    id_motivo INTEGER,
    descricao_motivo VARCHAR(500)
);
CREATE INDEX IF NOT EXISTS ix_silver_execucao_fisica_motivo_execucao ON silver.execucao_fisica_motivo (id_execucao_fisica);


CREATE TABLE IF NOT EXISTS silver.empenho (
    id BIGSERIAL PRIMARY KEY,
    id_projeto_investimento VARCHAR(30),
    ug_emitente INTEGER,
    nr_empenho VARCHAR(20),
    programa_trabalho VARCHAR(50),
    programa_trabalho_resumido VARCHAR(255),
    plano_interno VARCHAR(100),
    fonte VARCHAR(20),
    natureza_despesa INTEGER,
    valor_empenho NUMERIC(18, 2),
    sistema_origem_empenho VARCHAR(255),
    bd_origem_empenho VARCHAR(255),
    id_minuta VARCHAR(50),
    organizacao_empenho VARCHAR(500),
    data_emissao DATE,
    nome_situacao_minuta VARCHAR(255),
    unidade_orcamentaria VARCHAR(255),
    resultado_primario VARCHAR(255),
    acao_orcamentaria VARCHAR(255),
    codigo_autor_emenda VARCHAR(50),
    credor VARCHAR(500),
    aliquidar NUMERIC(18, 2),
    liquidado NUMERIC(18, 2),
    pago NUMERIC(18, 2),
    rpinscrito NUMERIC(18, 2),
    rpaliquidar NUMERIC(18, 2),
    rpaliquidado NUMERIC(18, 2),
    rppago NUMERIC(18, 2),
    descricao_empenho TEXT,
    batch_id UUID NOT NULL,
    extracted_at TIMESTAMPTZ NOT NULL,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (ug_emitente, nr_empenho, id_projeto_investimento)
);
CREATE INDEX IF NOT EXISTS ix_silver_empenho_projeto ON silver.empenho (id_projeto_investimento);


CREATE TABLE IF NOT EXISTS silver.contrato (
    id_contrato INTEGER PRIMARY KEY,
    id_projeto_investimento VARCHAR(30) NOT NULL,
    numero_contrato VARCHAR(50),
    vigencia_inicio_contrato DATE,
    vigencia_fim_contrato DATE,
    data_assinatura_contrato DATE,
    data_publicacao_contrato DATE,
    modalidade_contrato VARCHAR(255),
    objeto_contrato TEXT,
    processo VARCHAR(100),
    receita_despesa_contrato VARCHAR(20),
    orgao_contrato VARCHAR(500),
    cnpj_fornecedor_contrato VARCHAR(14),
    fornecedor_contrato VARCHAR(500),
    categoria_contrato VARCHAR(255),
    licitacao_numero VARCHAR(50),
    situacao_contrato VARCHAR(100),
    link_transparencia TEXT,
    valor_global_contrato NUMERIC(18, 2),
    valor_acumulado_contrato NUMERIC(18, 2),
    valor_utilizado_pi_contrato NUMERIC(18, 2),
    valor_incluido_contrato NUMERIC(18, 2),
    batch_id UUID NOT NULL,
    extracted_at TIMESTAMPTZ NOT NULL,
    _loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_silver_contrato_projeto ON silver.contrato (id_projeto_investimento);
