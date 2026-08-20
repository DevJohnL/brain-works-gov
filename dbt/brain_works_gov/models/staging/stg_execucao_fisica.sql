select
    id_execucao_fisica,
    id_projeto_investimento,
    percentual_execucao_fisica,
    dt_inicial_execucao,
    dt_final_execucao,
    tipo_instrumento,
    tipo_forma_execucao,
    dt_criacao_instrumento,
    dt_cadastro_execucao,
    dt_atualizacao_execucao
from {{ source('silver', 'execucao_fisica') }}
