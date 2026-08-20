select
    id_contrato,
    id_projeto_investimento,
    numero_contrato,
    data_assinatura_contrato,
    vigencia_inicio_contrato,
    vigencia_fim_contrato,
    situacao_contrato,
    orgao_contrato,
    fornecedor_contrato,
    cnpj_fornecedor_contrato,
    valor_global_contrato,
    valor_acumulado_contrato,
    valor_utilizado_pi_contrato,
    valor_incluido_contrato
from {{ source('silver', 'contrato') }}
