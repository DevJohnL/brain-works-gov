(function () {
  var CONFIG = window.BWG_CONFIG;

  var STATUS_META = {
    "Cadastrada": { color: "#898781", glyph: "•", label: "Cadastrada" },
    "Em execução": { color: "#2a78d6", glyph: "▶", label: "Em execução" },
    "Concluída": { color: "#0ca30c", glyph: "✓", label: "Concluída" },
    "Paralisada": { color: "#d03b3b", glyph: "⏸", label: "Paralisada" },
    "Inacabada": { color: "#d03b3b", glyph: "✕", label: "Inacabada" },
    "Cancelada": { color: "#d03b3b", glyph: "⊘", label: "Cancelada" },
  };
  var STATUS_ORDER = ["Em execução", "Concluída", "Cadastrada", "Paralisada", "Inacabada", "Cancelada"];

  var map = L.map("map", { preferCanvas: true }).setView([-14.5, -51.9], 4);

  L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
    maxZoom: 18,
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
  }).addTo(map);

  var clusterGroups = {};
  STATUS_ORDER.forEach(function (situacao) {
    clusterGroups[situacao] = L.markerClusterGroup({
      chunkedLoading: true,
      maxClusterRadius: 50,
      iconCreateFunction: makeClusterIcon(situacao),
    });
    map.addLayer(clusterGroups[situacao]);
  });

  function makeClusterIcon(situacao) {
    var meta = STATUS_META[situacao];
    return function (cluster) {
      var count = cluster.getChildCount();
      var size = count > 500 ? 44 : count > 50 ? 36 : 28;
      return L.divIcon({
        html:
          '<div class="bwg-pin" style="width:' +
          size +
          "px;height:" +
          size +
          "px;font-size:12px;font-weight:700;background:" +
          meta.color +
          '">' +
          count +
          "</div>",
        className: "",
        iconSize: [size, size],
      });
    };
  }

  function pinIcon(situacao) {
    var meta = STATUS_META[situacao] || STATUS_META["Cadastrada"];
    return L.divIcon({
      html: '<div class="bwg-pin" style="background:' + meta.color + '">' + meta.glyph + "</div>",
      className: "",
      iconSize: [22, 22],
    });
  }

  var brl = window.BWG_FORMAT.brl;

  function valorPrevistoAvisoHtml(value) {
    if (value === null || value === undefined || value === 0) {
      return '<span class="dado-aviso" title="A API do Obrasgov.br não informou o valor previsto desta obra">⚠ valor previsto não informado pela fonte</span>';
    }
    return escapeHtml(brl(value));
  }

  function valorExecutadoHtml(obra) {
    if (!obra.tem_execucao_financeira_registrada) {
      return '<span class="dado-aviso" title="A API do Obrasgov.br não retornou nenhum empenho ou contrato para esta obra">⚠ sem execução financeira registrada na fonte</span>';
    }
    return escapeHtml(brl(obra.valor_executado));
  }

  function popupHtml(obra) {
    var meta = STATUS_META[obra.situacao] || STATUS_META["Cadastrada"];
    return (
      '<div class="bwg-popup">' +
      "<h4>" +
      escapeHtml(obra.nome || "Obra sem nome") +
      "</h4>" +
      '<p style="color:' +
      meta.color +
      '">' +
      meta.glyph +
      " " +
      meta.label +
      "</p>" +
      "<p>" +
      valorPrevistoAvisoHtml(obra.valor_previsto) +
      (obra.valor_previsto ? " previsto" : "") +
      "</p>" +
      '<button type="button" data-sk-projeto="' +
      obra.sk_projeto +
      '">Ver detalhes</button>' +
      "</div>"
    );
  }

  function escapeHtml(str) {
    return String(str).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }

  var obrasBySkProjeto = {};

  function openModal(obra) {
    var meta = STATUS_META[obra.situacao] || STATUS_META["Cadastrada"];
    document.getElementById("modal-title").textContent = obra.nome || "Obra sem nome";
    var statusEl = document.getElementById("modal-status");
    statusEl.textContent = meta.glyph + " " + meta.label;
    statusEl.style.background = meta.color;

    var fields = [
      ["Município/UF", [obra.nome_uf, obra.uf].filter(Boolean).join(" — ") || "não informado"],
      ["Endereço", obra.endereco || "não informado"],
      ["Tipo de obra", [obra.natureza_intervencao, obra.especie_intervencao].filter(Boolean).join(" / ") || "não informado"],
      ["Início previsto", obra.dt_inicial_prevista || "não informado"],
      ["Fim previsto", obra.dt_final_prevista || "não informado"],
      ["Valor previsto", valorPrevistoAvisoHtml(obra.valor_previsto), true],
      ["Valor já gasto", valorExecutadoHtml(obra), true],
      [
        "Progresso da obra",
        obra.percentual_execucao_fisica === null || obra.percentual_execucao_fisica === undefined
          ? "não informado"
          : Number(obra.percentual_execucao_fisica).toLocaleString("pt-BR") + "%",
      ],
    ];

    var dl = document.getElementById("modal-fields");
    dl.innerHTML = fields
      .map(function (f) {
        var value = f[2] ? f[1] : escapeHtml(f[1]);
        return "<dt>" + escapeHtml(f[0]) + "</dt><dd>" + value + "</dd>";
      })
      .join("");

    document.getElementById("modal-overlay").classList.add("open");
  }

  document.getElementById("modal-close").addEventListener("click", function () {
    document.getElementById("modal-overlay").classList.remove("open");
  });
  document.getElementById("modal-overlay").addEventListener("click", function (evt) {
    if (evt.target.id === "modal-overlay") evt.currentTarget.classList.remove("open");
  });

  document.addEventListener("click", function (evt) {
    var btn = evt.target.closest && evt.target.closest("button[data-sk-projeto]");
    if (btn) {
      var obra = obrasBySkProjeto[btn.getAttribute("data-sk-projeto")];
      if (obra) openModal(obra);
    }
  });

  function buildLegend() {
    var el = document.getElementById("map-legend");
    el.innerHTML =
      "<h3>Situação da obra</h3>" +
      STATUS_ORDER.map(function (situacao) {
        var meta = STATUS_META[situacao];
        return (
          '<label><input type="checkbox" checked data-situacao="' +
          situacao +
          '"><span class="swatch" style="background:' +
          meta.color +
          '"></span>' +
          meta.glyph +
          " " +
          meta.label +
          "</label>"
        );
      }).join("");

    el.querySelectorAll("input[type=checkbox]").forEach(function (checkbox) {
      checkbox.addEventListener("change", function () {
        var situacao = checkbox.getAttribute("data-situacao");
        if (checkbox.checked) {
          map.addLayer(clusterGroups[situacao]);
        } else {
          map.removeLayer(clusterGroups[situacao]);
        }
      });
    });
  }

  function loadObras() {
    var url =
      CONFIG.postgrestUrl +
      "/mart_mapa_obras_resumo?select=sk_projeto,id_projeto_investimento,nome,situacao,natureza_intervencao,especie_intervencao,endereco,dt_inicial_prevista,dt_final_prevista,uf,nome_uf,regiao,latitude,longitude,valor_previsto,valor_executado,tem_execucao_financeira_registrada,percentual_execucao_fisica,dias_de_atraso_projetado";

    fetch(url)
      .then(function (resp) {
        if (!resp.ok) throw new Error("PostgREST respondeu " + resp.status);
        return resp.json();
      })
      .then(function (rows) {
        rows.forEach(function (obra) {
          obrasBySkProjeto[obra.sk_projeto] = obra;
          var group = clusterGroups[obra.situacao];
          if (!group) return;
          var marker = L.marker([obra.latitude, obra.longitude], { icon: pinIcon(obra.situacao) });
          marker.bindPopup(popupHtml(obra));
          group.addLayer(marker);
        });
        document.getElementById("map-status").textContent = rows.length.toLocaleString("pt-BR") + " obras carregadas";
      })
      .catch(function (err) {
        document.getElementById("map-status").textContent = "Falha ao carregar obras: " + err.message;
      });
  }

  buildLegend();
  loadObras();
})();
