with executado_projeto as (
    select
        sk_projeto,
        sum(case when tipo_movimento = 'EMPENHO' then least(coalesce(pago, 0), valor_principal) else 0 end)
            + sum(case when tipo_movimento = 'CONTRATO' then least(coalesce(valor_acumulado_contrato, 0), valor_principal) else 0 end) as valor_executado
    from {{ ref('fct_execucao_financeira') }}
    group by sk_projeto
)

select
    dl.uf,
    dl.nome_uf,
    dl.regiao,
    dp.ano_cadastro as ano,
    count(distinct dp.sk_projeto) as qtd_projetos,
    sum(coalesce(ip.valor_previsto, 0)) as valor_total_previsto,
    sum(coalesce(ep.valor_executado, 0)) as valor_total_executado
from {{ ref('dim_projeto') }} dp
join {{ ref('dim_localidade') }} dl on dl.uf = dp.uf_principal
left join {{ ref('int_investimento_previsto_projeto') }} ip on ip.id_projeto_investimento = dp.id_projeto_investimento
left join executado_projeto ep on ep.sk_projeto = dp.sk_projeto
group by dl.uf, dl.nome_uf, dl.regiao, dp.ano_cadastro
