{{ config(severity = 'warn') }}

select
    sk_projeto,
    id_projeto_investimento,
    situacao,
    percentual_execucao_fisica,
    valor_executado
from {{ ref('mart_mapa_obras_resumo') }}
where valor_executado = 0
    and (
        situacao = 'Concluída'
        or coalesce(percentual_execucao_fisica, 0) >= 50
    )
