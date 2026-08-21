with financeiro_projeto as (
    select
        sk_projeto,
        sum(case when tipo_movimento = 'EMPENHO' then valor_principal else 0 end) as valor_empenhado,
        sum(case when tipo_movimento = 'CONTRATO' then valor_principal else 0 end) as valor_contratado
    from {{ ref('fct_execucao_financeira') }}
    group by sk_projeto
)

select
    coalesce(dp.eixo, 'Não informado') as eixo,
    count(distinct dp.sk_projeto) as qtd_projetos,
    sum(coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0)) as valor_previsto
from {{ ref('dim_projeto') }} dp
left join financeiro_projeto fp on fp.sk_projeto = dp.sk_projeto
group by coalesce(dp.eixo, 'Não informado')
