with ufs as (
    select distinct uf_principal as uf
    from {{ ref('stg_projeto_investimento') }}
    where uf_principal is not null
)

select
    {{ dbt_utils.generate_surrogate_key(['uf']) }} as sk_localidade,
    uf,
    case uf
        when 'AC' then 'Acre' when 'AL' then 'Alagoas' when 'AP' then 'Amapá'
        when 'AM' then 'Amazonas' when 'BA' then 'Bahia' when 'CE' then 'Ceará'
        when 'DF' then 'Distrito Federal' when 'ES' then 'Espírito Santo'
        when 'GO' then 'Goiás' when 'MA' then 'Maranhão' when 'MT' then 'Mato Grosso'
        when 'MS' then 'Mato Grosso do Sul' when 'MG' then 'Minas Gerais'
        when 'PA' then 'Pará' when 'PB' then 'Paraíba' when 'PR' then 'Paraná'
        when 'PE' then 'Pernambuco' when 'PI' then 'Piauí' when 'RJ' then 'Rio de Janeiro'
        when 'RN' then 'Rio Grande do Norte' when 'RS' then 'Rio Grande do Sul'
        when 'RO' then 'Rondônia' when 'RR' then 'Roraima' when 'SC' then 'Santa Catarina'
        when 'SP' then 'São Paulo' when 'SE' then 'Sergipe' when 'TO' then 'Tocantins'
        else 'Não informado'
    end as nome_uf,
    case
        when uf in ('AC', 'AP', 'AM', 'PA', 'RO', 'RR', 'TO') then 'Norte'
        when uf in ('AL', 'BA', 'CE', 'MA', 'PB', 'PE', 'PI', 'RN', 'SE') then 'Nordeste'
        when uf in ('DF', 'GO', 'MT', 'MS') then 'Centro-Oeste'
        when uf in ('ES', 'MG', 'RJ', 'SP') then 'Sudeste'
        when uf in ('PR', 'RS', 'SC') then 'Sul'
        else 'Não informado'
    end as regiao
from ufs
