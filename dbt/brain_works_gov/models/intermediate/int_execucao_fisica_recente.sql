select f.*
from (
    select
        f.*,
        row_number() over (
            partition by f.sk_projeto
            order by f.sk_tempo desc nulls last, f.id_execucao_fisica desc
        ) as rn
    from {{ ref('fct_execucao_fisica') }} f
) f
where rn = 1
