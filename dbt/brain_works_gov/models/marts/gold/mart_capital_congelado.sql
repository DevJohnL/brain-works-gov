with projetos_paralisados as (
    select sk_projeto, id_projeto_investimento
    from {{ ref('dim_projeto') }}
    where situacao = 'Paralisada'
),
financeiro as (
    select
        ff.sk_projeto,
        sum(
            greatest(
                0,
                ff.valor_principal - least(coalesce(ff.valor_executado_bruto, 0), ff.valor_principal)
            )
        ) as valor_congelado
    from {{ ref('fct_execucao_financeira') }} ff
    join projetos_paralisados pp on pp.sk_projeto = ff.sk_projeto
    group by ff.sk_projeto
)

select
    count(distinct pp.id_projeto_investimento) as qtd_projetos_paralisados,
    coalesce(sum(f.valor_congelado), 0) as valor_total_congelado
from projetos_paralisados pp
left join financeiro f on f.sk_projeto = pp.sk_projeto
