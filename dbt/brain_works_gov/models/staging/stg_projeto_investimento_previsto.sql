select
    id_projeto_investimento,
    vl_investimento_previsto,
    desc_nome_fonte_recurso
from {{ source('silver', 'projeto_investimento_previsto') }}
