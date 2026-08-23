(function () {
  var CONFIG = window.BWG_CONFIG;

  var GROUPS = [
    {
      question: "Em que tipo de obra esse investimento está concentrado?",
      cards: [
        {
          key: "eixo",
          title: "Distribuição de Investimento por Eixo",
          description: "Econômico, Social, Administrativo ou Militar.",
          span: 12,
        },
      ],
    },
    {
      question: "Existe dinheiro gasto sem a obra correspondente andando?",
      cards: [
        {
          key: "risco",
          title: "Obras com Dinheiro Gasto mas Pouco Avanço",
          description: "As 15 obras onde o gasto financeiro mais destoa do progresso físico real.",
          span: 12,
          tall: true,
        },
      ],
    },
    {
      question: "Quais motivos mais paralisam obras — e quanto isso custa?",
      cards: [
        {
          key: "capital",
          title: "Capital Congelado em Obras Paralisadas",
          description: "Valor comprometido e não executado em projetos hoje parados.",
          span: 4,
          kpi: true,
        },
        {
          key: "pareto",
          title: "Principais Motivos de Paralisação",
          description: "Os 10 motivos que mais explicam obras paradas.",
          span: 8,
        },
      ],
    },
    {
      question: "Como a execução financeira evolui mês a mês?",
      cards: [
        {
          key: "financeiro_mensal",
          title: "Execução Financeira Mensal",
          description: "Valor planejado x executado por mês, nos lançamentos com data conhecida.",
          span: 12,
        },
      ],
    },
    {
      question: "Como o investimento se distribui entre os estados do Nordeste?",
      cards: [
        {
          key: "geo",
          title: "Distribuição Geográfica dos Investimentos",
          description: "Investimento previsto por UF (Nordeste).",
          span: 8,
        },
        {
          key: "ranking_uf",
          title: "Ranking por Estado",
          description: "Os estados com mais investimento previsto, do maior para o menor.",
          span: 4,
        },
      ],
    },
  ];

  var cardUrls = CONFIG.metabaseCardUrls || {};
  var groupsEl = document.getElementById("panel-groups");

  var availableGroups = GROUPS.map(function (group) {
    return { question: group.question, cards: group.cards.filter(function (c) { return !!cardUrls[c.key]; }) };
  }).filter(function (group) {
    return group.cards.length > 0;
  });

  if (availableGroups.length === 0) {
    groupsEl.innerHTML =
      '<div class="panel-section"><div class="panel-card span-12"><div class="panel-empty">' +
      "Os gráficos ainda estão sendo preparados. Aguarde alguns instantes e recarregue esta página." +
      "</div></div></div>";
  } else {
    groupsEl.innerHTML = availableGroups
      .map(function (group) {
        var cardsHtml = group.cards
          .map(function (s) {
            return (
              '<div class="panel-card span-' +
              s.span +
              (s.kpi ? " kpi" : "") +
              (s.tall ? " tall" : "") +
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
        return (
          '<section class="panel-section">' +
          '<h2 class="section-question">' +
          group.question +
          "</h2>" +
          '<div class="panel-grid">' +
          cardsHtml +
          "</div>" +
          "</section>"
        );
      })
      .join("");
  }

  var dashLink = document.getElementById("open-full-dashboard");
  if (CONFIG.metabaseDashboardUrl) {
    dashLink.href = CONFIG.metabaseDashboardUrl;
  } else {
    dashLink.style.display = "none";
  }

  var KPI_DEFS = [
    { field: "qtd_obras", label: "Obras no Nordeste", format: "int" },
    { field: "valor_total_previsto", label: "Investimento Previsto", format: "brl", tone: "good" },
    { field: "valor_total_executado", label: "Investimento Executado", format: "brl", tone: "good" },
    { field: "pct_execucao_media", label: "Progresso Médio das Obras", format: "pct" },
    { field: "qtd_paralisadas", label: "Obras Paralisadas", format: "int", tone: "bad" },
  ];

  function formatValue(value, format) {
    if (value === null || value === undefined) return "—";
    if (format === "brl") return window.BWG_FORMAT.brl(value);
    if (format === "pct") return Number(value).toLocaleString("pt-BR") + "%";
    return Number(value).toLocaleString("pt-BR");
  }

  function loadKpiStrip() {
    var el = document.getElementById("kpi-strip");
    if (!el) return;
    fetch(CONFIG.postgrestUrl + "/mart_visao_geral_nordeste")
      .then(function (resp) {
        if (!resp.ok) throw new Error("PostgREST respondeu " + resp.status);
        return resp.json();
      })
      .then(function (rows) {
        var row = rows[0];
        if (!row) return;
        el.innerHTML = KPI_DEFS.map(function (kpi) {
          return (
            '<div class="kpi-card"><span class="kpi-label">' +
            kpi.label +
            '</span><span class="kpi-value' +
            (kpi.tone ? " kpi-" + kpi.tone : "") +
            '">' +
            formatValue(row[kpi.field], kpi.format) +
            "</span></div>"
          );
        }).join("");
      })
      .catch(function (err) {
        el.innerHTML = '<div class="panel-empty">Falha ao carregar KPIs: ' + err.message + "</div>";
      });
  }

  var brl = window.BWG_FORMAT.brl;

  function valorPrevistoAvisoHtml(value) {
    if (value === null || value === undefined || value === 0) {
      return '<span class="dado-aviso" title="A API do Obrasgov.br não informou o valor previsto desta obra">⚠ não informado</span>';
    }
    return brl(value);
  }

  function escapeHtml(str) {
    return String(str).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }

  function loadVigenciaTable() {
    var el = document.getElementById("vigencia-section");
    if (!el) return;
    var url =
      CONFIG.postgrestUrl +
      "/mart_obras_vigencia?select=nome,situacao,uf,dt_inicial_prevista,dt_final_prevista,percentual_execucao_fisica,dias_de_atraso_projetado,valor_previsto" +
      "&order=dias_de_atraso_projetado.desc&limit=15";

    fetch(url)
      .then(function (resp) {
        if (!resp.ok) throw new Error("PostgREST respondeu " + resp.status);
        return resp.json();
      })
      .then(function (rows) {
        var rowsHtml = rows
          .map(function (obra) {
            var pct = obra.percentual_execucao_fisica === null ? 0 : Math.max(0, Math.min(100, obra.percentual_execucao_fisica));
            return (
              "<tr>" +
              "<td>" +
              "<div class=\"vigencia-nome\">" + escapeHtml(obra.nome || "Obra sem nome") + "</div>" +
              "<div class=\"vigencia-meta\">" + escapeHtml(obra.uf || "") + " — " + escapeHtml(obra.situacao || "") + "</div>" +
              "</td>" +
              "<td class=\"vigencia-datas\">" + (obra.dt_inicial_prevista || "?") + " → " + (obra.dt_final_prevista || "?") + "</td>" +
              "<td>" + valorPrevistoAvisoHtml(obra.valor_previsto) + "</td>" +
              "<td>" +
              '<div class="progress-bar"><div class="progress-fill" style="width:' + pct + '%"></div></div>' +
              '<span class="progress-label">' + (obra.percentual_execucao_fisica === null ? "não informado" : pct.toFixed(0) + "%") + "</span>" +
              "</td>" +
              "<td class=\"vigencia-atraso\">" + (obra.dias_de_atraso_projetado === null ? "—" : Number(obra.dias_de_atraso_projetado).toLocaleString("pt-BR") + " dias") + "</td>" +
              "</tr>"
            );
          })
          .join("");

        el.innerHTML =
          '<h2 class="section-question">Quais obras estão mais atrasadas em relação ao prazo previsto?</h2>' +
          '<div class="panel-card span-12">' +
          "<header><h2>Prazo e Progresso</h2><p>Início → fim previsto e % de progresso da obra, ordenado pelo maior atraso.</p></header>" +
          '<div class="vigencia-table-wrap">' +
          '<table class="vigencia-table">' +
          "<thead><tr><th>Obra</th><th>Prazo previsto</th><th>Valor previsto</th><th>Progresso da obra</th><th>Atraso</th></tr></thead>" +
          "<tbody>" +
          rowsHtml +
          "</tbody>" +
          "</table>" +
          "</div>" +
          "</div>";
      })
      .catch(function (err) {
        el.innerHTML = '<div class="panel-card span-12"><div class="panel-empty">Falha ao carregar vigência: ' + err.message + "</div></div>";
      });
  }

  loadKpiStrip();
  loadVigenciaTable();
})();
