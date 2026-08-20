select
    {{ dbt_utils.generate_surrogate_key(['chave_natural']) }} as sk_orgao,
    cnpj,
    nome,
    papeis
from {{ ref('int_orgao_uniao') }}
