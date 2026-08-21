{% snapshot snap_projeto_situacao %}

{{
    config(
        target_schema='snapshots',
        unique_key='id_projeto_investimento',
        strategy='check',
        check_cols=['situacao'],
    )
}}

select
    id_projeto_investimento,
    situacao,
    dt_inicial_efetiva,
    dt_final_efetiva
from {{ source('silver', 'projeto_investimento') }}

{% endsnapshot %}
