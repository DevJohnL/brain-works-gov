with financeiro_projeto as (
    select
        ff.sk_projeto,
        sum(case when ff.tipo_movimento = 'EMPENHO' then ff.valor_principal else 0 end) as valor_empenhado,
        sum(case when ff.tipo_movimento = 'EMPENHO' then coalesce(ff.pago, 0) else 0 end) as valor_pago,
        sum(case when ff.tipo_movimento = 'CONTRATO' then ff.valor_principal else 0 end) as valor_contratado,
        sum(case when ff.tipo_movimento = 'CONTRATO' then coalesce(ff.valor_acumulado_contrato, 0) else 0 end) as valor_acumulado_contrato
    from {{ ref('fct_execucao_financeira') }} ff
    group by ff.sk_projeto
)

select
    dp.sk_projeto,
    dp.id_projeto_investimento,
    dp.nome,
    dp.situacao,
    dp.uf_principal as uf,
    dl.regiao,
    dp.dt_inicial_prevista,
    fr.percentual_execucao_fisica,
    fr.dias_de_atraso_projetado,
    coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0) as valor_previsto,
    coalesce(fp.valor_pago, 0) + coalesce(fp.valor_acumulado_contrato, 0) as valor_executado,
    case
        when (coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0)) > 0
            then round(
                100.0 * least(
                    coalesce(fp.valor_pago, 0) + coalesce(fp.valor_acumulado_contrato, 0),
                    coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0)
                )
                / (coalesce(fp.valor_empenhado, 0) + coalesce(fp.valor_contratado, 0)),
                2
            )
    end as percentual_execucao_financeira
from {{ ref('dim_projeto') }} dp
join {{ ref('int_execucao_fisica_recente') }} fr on fr.sk_projeto = dp.sk_projeto
left join financeiro_projeto fp on fp.sk_projeto = dp.sk_projeto
left join {{ ref('dim_localidade') }} dl on dl.uf = dp.uf_principal
where fr.percentual_execucao_fisica is not null
