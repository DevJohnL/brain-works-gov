{{
    config(
        materialized='table'
    )
}}

with datas as (
    {{ dbt_utils.date_spine(
        datepart="day",
        start_date="cast('2010-01-01' as date)",
        end_date="cast('2031-01-01' as date)"
    ) }}
)

select
    cast(to_char(date_day, 'YYYYMMDD') as integer) as sk_tempo,
    date_day as data,
    extract(year from date_day)::smallint as ano,
    extract(quarter from date_day)::smallint as trimestre,
    extract(month from date_day)::smallint as mes,
    trim(to_char(date_day, 'TMMonth')) as mes_nome,
    extract(day from date_day)::smallint as dia,
    extract(isodow from date_day)::smallint as dia_semana,
    trim(to_char(date_day, 'TMDay')) as dia_semana_nome,
    extract(isodow from date_day) in (6, 7) as is_fim_de_semana,
    extract(week from date_day)::smallint as semana_do_ano
from datas
