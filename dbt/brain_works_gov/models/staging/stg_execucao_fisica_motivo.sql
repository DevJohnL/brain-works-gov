select
    id_execucao_fisica,
    descricao_motivo
from (
    select
        id_execucao_fisica,
        descricao_motivo,
        row_number() over (
            partition by id_execucao_fisica
            order by id_motivo nulls last
        ) as rn
    from {{ source('silver', 'execucao_fisica_motivo') }}
) ranked
where rn = 1
