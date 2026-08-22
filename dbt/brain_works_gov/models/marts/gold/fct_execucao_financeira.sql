with empenho as (
    select
        'EMPENHO' as tipo_movimento,
        id_projeto_investimento,
        nr_empenho as documento,
        credor as contraparte,
        nome_situacao_minuta as situacao,
        data_emissao as dt_movimento,
        valor_empenho as valor_principal,
        aliquidar,
        liquidado,
        pago,
        rpinscrito,
        rpaliquidar,
        rpaliquidado,
        rppago,
        cast(null as numeric(18, 2)) as valor_acumulado_contrato,
        cast(null as numeric(18, 2)) as valor_utilizado_pi_contrato,
        cast(null as numeric(18, 2)) as valor_incluido_contrato
    from {{ ref('stg_empenho') }}
),
contrato as (
    select
        'CONTRATO' as tipo_movimento,
        id_projeto_investimento,
        numero_contrato as documento,
        fornecedor_contrato as contraparte,
        situacao_contrato as situacao,
        data_assinatura_contrato as dt_movimento,
        valor_global_contrato as valor_principal,
        cast(null as numeric(18, 2)) as aliquidar,
        cast(null as numeric(18, 2)) as liquidado,
        cast(null as numeric(18, 2)) as pago,
        cast(null as numeric(18, 2)) as rpinscrito,
        cast(null as numeric(18, 2)) as rpaliquidar,
        cast(null as numeric(18, 2)) as rpaliquidado,
        cast(null as numeric(18, 2)) as rppago,
        valor_acumulado_contrato,
        valor_utilizado_pi_contrato,
        valor_incluido_contrato
    from {{ ref('stg_contrato') }}
),
movimentos as (
    select * from empenho
    union all
    select * from contrato
),
projeto as (
    select sk_projeto, id_projeto_investimento, uf_principal from {{ ref('dim_projeto') }}
),
localidade as (
    select sk_localidade, uf from {{ ref('dim_localidade') }}
),
orgao as (
    select sk_orgao, nome from {{ ref('dim_orgao') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['movimentos.tipo_movimento', 'movimentos.id_projeto_investimento', 'movimentos.documento']) }} as sk_execucao_financeira,
    movimentos.tipo_movimento,
    movimentos.documento,
    movimentos.situacao,
    projeto.sk_projeto,
    orgao.sk_orgao,
    localidade.sk_localidade,
    cast(to_char(movimentos.dt_movimento, 'YYYYMMDD') as integer) as sk_tempo,
    movimentos.dt_movimento,
    movimentos.valor_principal,
    movimentos.aliquidar,
    movimentos.liquidado,
    movimentos.pago,
    movimentos.rpinscrito,
    movimentos.rpaliquidar,
    movimentos.rpaliquidado,
    movimentos.rppago,
    movimentos.valor_acumulado_contrato,
    movimentos.valor_utilizado_pi_contrato,
    movimentos.valor_incluido_contrato,
    case
        when movimentos.tipo_movimento = 'EMPENHO'
            then coalesce(movimentos.pago, movimentos.liquidado)
        else coalesce(
            movimentos.valor_acumulado_contrato,
            movimentos.valor_utilizado_pi_contrato,
            movimentos.valor_incluido_contrato
        )
    end as valor_executado_bruto
from movimentos
left join projeto on projeto.id_projeto_investimento = movimentos.id_projeto_investimento
left join localidade on localidade.uf = projeto.uf_principal
left join orgao on orgao.nome = movimentos.contraparte
