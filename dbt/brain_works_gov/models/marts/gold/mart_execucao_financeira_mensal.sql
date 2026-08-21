select
    date_trunc('month', dt_movimento)::date as mes,
    sum(case when tipo_movimento = 'EMPENHO' then valor_principal else 0 end)
        + sum(case when tipo_movimento = 'CONTRATO' then valor_principal else 0 end) as valor_planejado,
    sum(case when tipo_movimento = 'EMPENHO' then least(coalesce(pago, 0), valor_principal) else 0 end)
        + sum(case when tipo_movimento = 'CONTRATO' then least(coalesce(valor_acumulado_contrato, 0), valor_principal) else 0 end) as valor_executado
from {{ ref('fct_execucao_financeira') }}
where dt_movimento is not null
group by date_trunc('month', dt_movimento)::date
order by mes
