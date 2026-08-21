window.BWG_CONFIG = Object.assign(
  {
    postgrestUrl: "http://localhost:3001",
    airflowUrl: "http://localhost:8080",
    airflowDagId: "obrasgov_pipeline",
    airflowUser: "web_trigger",
    airflowPassword: "BrainWorksGovWeb#2026",
    metabaseDashboardUrl: null,
    metabaseCardUrls: {},
  },
  window.BWG_CONFIG || {}
);
