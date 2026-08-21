(function () {
  var CONFIG = window.BWG_CONFIG;

  var SECTIONS = [
    {
      key: "risco",
      title: "Risco de Gestão: Execução Financeira x Física",
      description: "Um ponto por projeto — dinheiro gasto sem obra andando é risco.",
      span: 8,
    },
    {
      key: "capital",
      title: "Capital Congelado em Obras Paralisadas",
      description: "Valor comprometido e não executado em projetos hoje parados.",
      span: 4,
      kpi: true,
    },
    {
      key: "pareto",
      title: "Pareto de Motivos de Paralisação",
      description: "Quais motivos concentram a maior parte das obras paralisadas.",
      span: 6,
    },
    {
      key: "geo",
      title: "Distribuição Geográfica dos Investimentos",
      description: "Investimento previsto por UF.",
      span: 6,
    },
  ];

  var cardUrls = CONFIG.metabaseCardUrls || {};
  var grid = document.getElementById("panel-grid");

  var available = SECTIONS.filter(function (s) {
    return !!cardUrls[s.key];
  });

  if (available.length === 0) {
    grid.innerHTML =
      '<div class="panel-card span-12"><div class="panel-empty">' +
      "Dashboards do Metabase ainda não foram provisionados. Rode <code>make metabase-provision</code> e recarregue esta página." +
      "</div></div>";
    return;
  }

  grid.innerHTML = available
    .map(function (s) {
      return (
        '<div class="panel-card span-' +
        s.span +
        (s.kpi ? " kpi" : "") +
        '">' +
        "<header><h2>" +
        s.title +
        "</h2><p>" +
        s.description +
        "</p></header>" +
        '<iframe src="' +
        cardUrls[s.key] +
        '#titled=false&bordered=false" loading="lazy"></iframe>' +
        "</div>"
      );
    })
    .join("");

  var dashLink = document.getElementById("open-full-dashboard");
  if (CONFIG.metabaseDashboardUrl) {
    dashLink.href = CONFIG.metabaseDashboardUrl;
  } else {
    dashLink.style.display = "none";
  }
})();
