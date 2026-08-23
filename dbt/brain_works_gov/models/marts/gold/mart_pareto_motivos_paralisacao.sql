with projetos_paralisados as (
    select
        dp.id_projeto_investimento,
        coalesce(fr.motivo_paralisacao, 'Não informado') as motivo_paralisacao
    from {{ ref('dim_projeto') }} dp
    left join {{ ref('int_execucao_fisica_recente') }} fr on fr.sk_projeto = dp.sk_projeto
    where dp.situacao = 'Paralisada'
),
contagem as (
    select
        motivo_paralisacao,
        count(distinct id_projeto_investimento) as qtd_projetos
    from projetos_paralisados
    group by motivo_paralisacao
)

select
    motivo_paralisacao,
    qtd_projetos,
    round(100.0 * qtd_projetos / sum(qtd_projetos) over (), 2) as pct_projetos,
    round(
        100.0 * sum(qtd_projetos) over (order by qtd_projetos desc rows unbounded preceding)
        / sum(qtd_projetos) over (),
        2
    ) as pct_projetos_cumulativo
from contagem
order by qtd_projetos desc
