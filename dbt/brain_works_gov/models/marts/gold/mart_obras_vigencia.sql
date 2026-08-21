with financeiro_projeto as (
    select
        sk_projeto,
        sum(case when tipo_movimento = 'EMPENHO' then valor_principal else 0 end) as valor_empenhado,
        sum(case when tipo_movimento = 'EMPENHO' then least(coalesce(pago, 0), valor_principal) else 0 end) as valor_pago,
        sum(case when tipo_movimento = 'CONTRATO' then valor_principal else 0 end) as valor_contratado,
        sum(case when tipo_movimento = 'CONTRATO' then least(coalesce(valor_acumulado_contrato, 0), valor_principal) else 0 end) as valor_acumulado_contrato
    from {{ ref('fct_execucao_financeira') }}
    group by sk_projeto
)

select
    dp.sk_projeto,
    dp.id_projeto_investimento,
    dp.nome,
    dp.situacao,
    dp.uf_principal as uf,
    dp.dt_inicial_prevista,
    dp.dt_final_prevista,
    fr.percentual_execucao_fisica,
    fr.dias_de_atraso_projetado,
    coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0) as valor_previsto,
    coalesce(fp.valor_pago, 0) + coalesce(fp.valor_acumulado_contrato, 0) as valor_executado
from {{ ref('dim_projeto') }} dp
join {{ ref('int_execucao_fisica_recente') }} fr on fr.sk_projeto = dp.sk_projeto
left join financeiro_projeto fp on fp.sk_projeto = dp.sk_projeto
where dp.dt_inicial_prevista between '2000-01-01' and '2035-01-01'
    and dp.dt_final_prevista between '2000-01-01' and '2035-01-01'
