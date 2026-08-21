(function () {
  var CONFIG = window.BWG_CONFIG;
  var POLL_INTERVAL_MS = 15000;

  var btn = document.getElementById("update-data-btn");
  if (!btn) return;

  btn.disabled = false;
  btn.removeAttribute("title");

  var statusEl = document.getElementById("pipeline-status") || document.getElementById("map-status");

  function authHeader() {
    return "Basic " + btoa(CONFIG.airflowUser + ":" + CONFIG.airflowPassword);
  }

  function setStatus(text) {
    if (statusEl) statusEl.textContent = text;
  }

  function pollDagRun(dagRunId) {
    var url = CONFIG.airflowUrl + "/api/v1/dags/" + CONFIG.airflowDagId + "/dagRuns/" + dagRunId;
    fetch(url, { headers: { Authorization: authHeader() } })
      .then(function (resp) {
        if (!resp.ok) throw new Error("Airflow respondeu " + resp.status);
        return resp.json();
      })
      .then(function (run) {
        if (run.state === "success") {
          setStatus("Ingestão concluída — recarregue a página para ver os dados novos");
          btn.disabled = false;
        } else if (run.state === "failed" || run.state === "error") {
          setStatus("Ingestão falhou (" + run.state + ") — veja os logs no Airflow");
          btn.disabled = false;
        } else {
          setStatus("Ingestão em andamento (" + run.state + ")…");
          setTimeout(function () {
            pollDagRun(dagRunId);
          }, POLL_INTERVAL_MS);
        }
      })
      .catch(function (err) {
        setStatus("Falha ao acompanhar a ingestão: " + err.message);
        btn.disabled = false;
      });
  }

  btn.addEventListener("click", function () {
    btn.disabled = true;
    setStatus("Disparando ingestão no Airflow…");

    fetch(CONFIG.airflowUrl + "/api/v1/dags/" + CONFIG.airflowDagId + "/dagRuns", {
      method: "POST",
      headers: {
        Authorization: authHeader(),
        "Content-Type": "application/json",
      },
      body: JSON.stringify({}),
    })
      .then(function (resp) {
        if (!resp.ok) throw new Error("Airflow respondeu " + resp.status);
        return resp.json();
      })
      .then(function (run) {
        setStatus("Ingestão disparada — o mapa e o painel continuam com os dados atuais até terminar");
        pollDagRun(run.dag_run_id);
      })
      .catch(function (err) {
        setStatus("Falha ao disparar a ingestão: " + err.message);
        btn.disabled = false;
      });
  });
})();
