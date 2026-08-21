window.BWG_CONFIG = Object.assign(
  {
    postgrestUrl: "http://localhost:3001",
    airflowUrl: "http://localhost:8080",
    airflowDagId: "obrasgov_pipeline",
    metabaseDashboardUrl: null,
    metabaseCardUrls: {},
  },
  window.BWG_CONFIG || {}
);
