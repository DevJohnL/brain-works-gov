select
    id_projeto_investimento,
    sum(vl_investimento_previsto) as valor_previsto
from {{ ref('stg_projeto_investimento_previsto') }}
group by id_projeto_investimento
