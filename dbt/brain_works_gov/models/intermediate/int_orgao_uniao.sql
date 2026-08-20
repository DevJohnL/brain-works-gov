with responsaveis as (
    select cnpj_organizacao_resp as cnpj, organizacao_resp as nome, 'Órgão Responsável' as papel
    from {{ ref('stg_projeto_investimento') }}
    where organizacao_resp is not null
),
papeis_projeto as (
    select cnpj, nome, papel
    from {{ ref('stg_projeto_orgaos') }}
),
orgaos_contrato as (
    select cnpj_fornecedor_contrato as cnpj, fornecedor_contrato as nome, 'Fornecedor' as papel
    from {{ ref('stg_contrato') }}
    where fornecedor_contrato is not null
    union all
    select null as cnpj, orgao_contrato as nome, 'Órgão Contratante' as papel
    from {{ ref('stg_contrato') }}
    where orgao_contrato is not null
),
orgaos_empenho as (
    select null as cnpj, organizacao_empenho as nome, 'Órgão Emitente' as papel
    from {{ ref('stg_empenho') }}
    where organizacao_empenho is not null
    union all
    select null as cnpj, credor as nome, 'Credor' as papel
    from {{ ref('stg_empenho') }}
    where credor is not null
),
todas_ocorrencias as (
    select * from responsaveis
    union all
    select * from papeis_projeto
    union all
    select * from orgaos_contrato
    union all
    select * from orgaos_empenho
)
select
    nome as chave_natural,
    -- o nome (já higienizado na Silver) é a chave de conformação; o CNPJ é
    -- só preenchido quando alguma ocorrência da organização o trouxe
    max(cnpj) as cnpj,
    nome,
    array_agg(distinct papel order by papel) as papeis
from todas_ocorrencias
group by nome
