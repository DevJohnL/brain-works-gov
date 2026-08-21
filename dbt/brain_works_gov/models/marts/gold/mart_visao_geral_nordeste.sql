with financeiro_projeto as (
    select
        sk_projeto,
        sum(case when tipo_movimento = 'EMPENHO' then valor_principal else 0 end) as valor_empenhado,
        sum(case when tipo_movimento = 'EMPENHO' then least(coalesce(pago, 0), valor_principal) else 0 end) as valor_pago,
        sum(case when tipo_movimento = 'CONTRATO' then valor_principal else 0 end) as valor_contratado,
        sum(case when tipo_movimento = 'CONTRATO' then least(coalesce(valor_acumulado_contrato, 0), valor_principal) else 0 end) as valor_acumulado_contrato
    from {{ ref('fct_execucao_financeira') }}
    group by sk_projeto
)

select
    count(distinct dp.sk_projeto) as qtd_obras,
    sum(coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0)) as valor_total_previsto,
    sum(coalesce(fp.valor_pago, 0) + coalesce(fp.valor_acumulado_contrato, 0)) as valor_total_executado,
    round(avg(fr.percentual_execucao_fisica), 2) as pct_execucao_media,
    count(distinct case when dp.situacao = 'Paralisada' then dp.sk_projeto end) as qtd_paralisadas
from {{ ref('dim_projeto') }} dp
left join financeiro_projeto fp on fp.sk_projeto = dp.sk_projeto
left join {{ ref('int_execucao_fisica_recente') }} fr on fr.sk_projeto = dp.sk_projeto
