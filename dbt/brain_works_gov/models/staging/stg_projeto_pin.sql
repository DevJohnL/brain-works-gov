{{ config(materialized='table') }}

with parsed as (
    select
        id_projeto_investimento,
        pin,
        (regexp_match(pin, 'POINT\s*\(\s*([-0-9.]+)\s+([-0-9.]+)\s*\)'))[1]::numeric as longitude,
        (regexp_match(pin, 'POINT\s*\(\s*([-0-9.]+)\s+([-0-9.]+)\s*\)'))[2]::numeric as latitude
    from {{ source('silver', 'projeto_pin') }}
    where pin is not null
)

select
    id_projeto_investimento,
    pin,
    latitude,
    longitude
from parsed
where latitude is not null
    and longitude is not null
    and abs(latitude) <= 90
    and abs(longitude) <= 180
