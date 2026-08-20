with executores as (
    select cnpj_executor as cnpj, organizacao_executor as nome, 'Executor' as papel
    from {{ source('silver', 'projeto_executor') }}
    where organizacao_executor is not null
),
repassadores as (
    select cnpj_repassador as cnpj, organizacao_repassador as nome, 'Repassador' as papel
    from {{ source('silver', 'projeto_repassador') }}
    where organizacao_repassador is not null
),
tomadores as (
    select cnpj_tomador as cnpj, organizacao_tomador as nome, 'Tomador' as papel
    from {{ source('silver', 'projeto_tomador') }}
    where organizacao_tomador is not null
)
select * from executores
union all
select * from repassadores
union all
select * from tomadores
