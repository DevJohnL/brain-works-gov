with projeto as (
    select * from {{ ref('stg_projeto_investimento') }}
),
eixo as (
    select * from {{ ref('stg_projeto_eixo') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['projeto.id_projeto_investimento']) }} as sk_projeto,
    projeto.id_projeto_investimento,
    projeto.nome,
    projeto.projeto_estruturante,
    projeto.natureza_intervencao,
    projeto.especie_intervencao,
    projeto.situacao,
    eixo.eixo,
    eixo.tipo,
    eixo.subtipo,
    projeto.populacao_beneficiada,
    projeto.qtd_empregos_gerados,
    projeto.dt_inicial_prevista,
    projeto.dt_final_prevista,
    projeto.dt_cadastro,
    projeto.ano_cadastro,
    projeto.dt_inicial_efetiva,
    projeto.dt_final_efetiva,
    projeto.sistema_resp,
    projeto.possui_estudo_viabilidade,
    projeto.cep,
    projeto.endereco,
    projeto.uf_principal
from projeto
left join eixo on eixo.id_projeto_investimento = projeto.id_projeto_investimento
