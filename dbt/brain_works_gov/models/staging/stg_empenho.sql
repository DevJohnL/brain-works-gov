select
    id_projeto_investimento,
    ug_emitente,
    nr_empenho,
    organizacao_empenho,
    credor,
    data_emissao,
    nome_situacao_minuta,
    valor_empenho,
    aliquidar,
    liquidado,
    pago,
    rpinscrito,
    rpaliquidar,
    rpaliquidado,
    rppago
from {{ source('silver', 'empenho') }}
