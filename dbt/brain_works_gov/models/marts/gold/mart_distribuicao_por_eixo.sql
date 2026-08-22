select
    coalesce(dp.eixo, 'Não informado') as eixo,
    count(distinct dp.sk_projeto) as qtd_projetos,
    sum(coalesce(ip.valor_previsto, 0)) as valor_previsto
from {{ ref('dim_projeto') }} dp
left join {{ ref('int_investimento_previsto_projeto') }} ip on ip.id_projeto_investimento = dp.id_projeto_investimento
group by coalesce(dp.eixo, 'Não informado')
