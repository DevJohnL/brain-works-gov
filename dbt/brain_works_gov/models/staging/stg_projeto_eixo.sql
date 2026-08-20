select
    id_projeto_investimento,
    eixo,
    tipo,
    subtipo
from (
    select
        id_projeto_investimento,
        eixo,
        tipo,
        subtipo,
        row_number() over (
            partition by id_projeto_investimento
            order by id_eixo nulls last
        ) as rn
    from {{ source('silver', 'projeto_eixo') }}
) ranked
where rn = 1
