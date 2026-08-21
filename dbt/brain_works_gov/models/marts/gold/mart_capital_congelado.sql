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
                case
                    when ff.tipo_movimento = 'EMPENHO' then ff.valor_principal - coalesce(ff.pago, 0)
                    when ff.tipo_movimento = 'CONTRATO' then ff.valor_principal - coalesce(ff.valor_acumulado_contrato, 0)
                    else 0
                end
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
