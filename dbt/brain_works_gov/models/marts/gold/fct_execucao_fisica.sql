with execucao as (
    select * from {{ ref('stg_execucao_fisica') }}
),
motivo as (
    select * from {{ ref('stg_execucao_fisica_motivo') }}
),
projeto as (
    select sk_projeto, id_projeto_investimento, dt_final_prevista, uf_principal
    from {{ ref('dim_projeto') }}
),
localidade as (
    select sk_localidade, uf from {{ ref('dim_localidade') }}
)

select
    execucao.id_execucao_fisica,
    projeto.sk_projeto,
    localidade.sk_localidade,
    cast(to_char(coalesce(execucao.dt_atualizacao_execucao, execucao.dt_cadastro_execucao), 'YYYYMMDD') as integer) as sk_tempo,
    execucao.percentual_execucao_fisica,
    execucao.tipo_instrumento,
    execucao.tipo_forma_execucao,
    execucao.dt_inicial_execucao,
    execucao.dt_final_execucao,
    projeto.dt_final_prevista,
    case
        when projeto.dt_final_prevista is not null
            then coalesce(execucao.dt_final_execucao, current_date) - projeto.dt_final_prevista
    end as dias_de_atraso_projetado,
    motivo.descricao_motivo as motivo_paralisacao
from execucao
left join projeto on projeto.id_projeto_investimento = execucao.id_projeto_investimento
left join localidade on localidade.uf = projeto.uf_principal
left join motivo on motivo.id_execucao_fisica = execucao.id_execucao_fisica
