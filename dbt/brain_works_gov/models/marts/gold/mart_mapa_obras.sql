with pin as (
    select * from {{ ref('stg_projeto_pin') }}
    where latitude is not null
        and longitude is not null
        and latitude between -19 and 2
        and longitude between -49 and -32
),
projeto as (
    select * from {{ ref('dim_projeto') }}
),
localidade as (
    select sk_localidade, uf, nome_uf, regiao from {{ ref('dim_localidade') }}
),
financeiro_projeto as (
    select
        sk_projeto,
        sum(case when tipo_movimento = 'EMPENHO' then least(coalesce(pago, 0), valor_principal) else 0 end) as valor_pago,
        sum(case when tipo_movimento = 'CONTRATO' then least(coalesce(valor_acumulado_contrato, 0), valor_principal) else 0 end) as valor_acumulado_contrato
    from {{ ref('fct_execucao_financeira') }}
    group by sk_projeto
),
fisica as (
    select sk_projeto, percentual_execucao_fisica, dias_de_atraso_projetado
    from {{ ref('int_execucao_fisica_recente') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['pin.id_projeto_investimento', 'pin.latitude', 'pin.longitude']) }} as sk_pin,
    projeto.sk_projeto,
    projeto.id_projeto_investimento,
    projeto.nome,
    projeto.situacao,
    projeto.natureza_intervencao,
    projeto.especie_intervencao,
    projeto.endereco,
    projeto.dt_inicial_prevista,
    projeto.dt_final_prevista,
    localidade.uf,
    localidade.nome_uf,
    localidade.regiao,
    pin.latitude,
    pin.longitude,
    coalesce(ip.valor_previsto, 0) as valor_previsto,
    coalesce(fp.valor_pago, 0) + coalesce(fp.valor_acumulado_contrato, 0) as valor_executado,
    fisica.percentual_execucao_fisica,
    fisica.dias_de_atraso_projetado
from pin
join projeto on projeto.id_projeto_investimento = pin.id_projeto_investimento
left join localidade on localidade.uf = projeto.uf_principal
left join {{ ref('int_investimento_previsto_projeto') }} ip on ip.id_projeto_investimento = projeto.id_projeto_investimento
left join financeiro_projeto fp on fp.sk_projeto = projeto.sk_projeto
left join fisica on fisica.sk_projeto = projeto.sk_projeto
