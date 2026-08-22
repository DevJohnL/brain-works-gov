with financeiro_projeto as (
    select
        sk_projeto,
        sum(least(coalesce(valor_executado_bruto, 0), valor_principal)) as valor_executado
    from {{ ref('fct_execucao_financeira') }}
    group by sk_projeto
)

select
    count(distinct dp.sk_projeto) as qtd_obras,
    sum(coalesce(ip.valor_previsto, 0)) as valor_total_previsto,
    sum(coalesce(fp.valor_executado, 0)) as valor_total_executado,
    round(avg(fr.percentual_execucao_fisica), 2) as pct_execucao_media,
    count(distinct case when dp.situacao = 'Paralisada' then dp.sk_projeto end) as qtd_paralisadas
from {{ ref('dim_projeto') }} dp
left join {{ ref('int_investimento_previsto_projeto') }} ip on ip.id_projeto_investimento = dp.id_projeto_investimento
left join financeiro_projeto fp on fp.sk_projeto = dp.sk_projeto
left join {{ ref('int_execucao_fisica_recente') }} fr on fr.sk_projeto = dp.sk_projeto
