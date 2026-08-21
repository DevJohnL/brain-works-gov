select
    dl.uf,
    dl.nome_uf,
    dl.regiao,
    dp.ano_cadastro as ano,
    count(distinct dp.sk_projeto) as qtd_projetos,
    sum(ff.valor_principal) as valor_total_previsto,
    sum(
        case
            when ff.tipo_movimento = 'EMPENHO' then coalesce(ff.pago, 0)
            when ff.tipo_movimento = 'CONTRATO' then coalesce(ff.valor_acumulado_contrato, 0)
            else 0
        end
    ) as valor_total_executado
from {{ ref('fct_execucao_financeira') }} ff
join {{ ref('dim_projeto') }} dp on dp.sk_projeto = ff.sk_projeto
join {{ ref('dim_localidade') }} dl on dl.sk_localidade = ff.sk_localidade
group by dl.uf, dl.nome_uf, dl.regiao, dp.ano_cadastro
