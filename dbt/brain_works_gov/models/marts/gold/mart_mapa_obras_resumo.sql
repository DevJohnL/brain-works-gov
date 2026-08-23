{{ config(materialized='view') }}

select distinct on (sk_projeto)
    sk_projeto,
    id_projeto_investimento,
    nome,
    situacao,
    natureza_intervencao,
    especie_intervencao,
    endereco,
    dt_inicial_prevista,
    dt_final_prevista,
    uf,
    nome_uf,
    regiao,
    latitude,
    longitude,
    valor_previsto,
    valor_executado,
    tem_execucao_financeira_registrada,
    percentual_execucao_fisica,
    dias_de_atraso_projetado
from {{ ref('mart_mapa_obras') }}
order by sk_projeto, sk_pin
