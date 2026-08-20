from dataclasses import dataclass


@dataclass(frozen=True)
class EndpointSpec:


    name: str
    path: str
    table: str
    paginated: bool = True


ENDPOINTS: dict[str, EndpointSpec] = {
    spec.name: spec
    for spec in (
        EndpointSpec("projeto-investimento", "/projeto-investimento", "bronze.projeto_investimento"),
        EndpointSpec("execucao-fisica", "/execucao-fisica", "bronze.execucao_fisica"),
        EndpointSpec("empenho", "/empenho", "bronze.empenho"),
        EndpointSpec("contrato", "/contrato", "bronze.contrato"),
        EndpointSpec("geometria", "/geometria", "bronze.geometria"),
        EndpointSpec(
            "historico-situacao-cancelada-paralisada",
            "/historico-situacao-cancelada-paralisada",
            "bronze.historico_situacao_cancelada_paralisada",
        ),
        EndpointSpec("estudo-viabilidade", "/estudo-viabilidade", "bronze.estudo_viabilidade"),
        EndpointSpec("data-atualizacao", "/data-atualizacao", "bronze.data_atualizacao", paginated=False),
    )
}
