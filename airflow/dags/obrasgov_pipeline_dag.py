
from datetime import datetime, timedelta
from pathlib import Path

from airflow.decorators import dag, task
from airflow.providers.common.sql.operators.sql import SQLExecuteQueryOperator
from airflow.providers.common.sql.sensors.sql import SqlSensor
from cosmos import DbtTaskGroup, ExecutionConfig, ExecutionMode, ProfileConfig, ProjectConfig, RenderConfig
from cosmos.operators.local import DbtSnapshotLocalOperator

REPO_ROOT = Path(__file__).resolve().parents[2]
DBT_PROJECT_DIR = REPO_ROOT / "dbt" / "brain_works_gov"
SQL_SILVER_DIR = REPO_ROOT / "sql" / "silver"

POSTGRES_CONN_ID = "obrasgov_postgres"

profile_config = ProfileConfig(
    profile_name="brain_works_gov",
    target_name="dev",
    profiles_yml_filepath=DBT_PROJECT_DIR / "profiles.yml",
)

execution_config = ExecutionConfig(
    execution_mode=ExecutionMode.LOCAL,
)

render_config = RenderConfig(dbt_deps=False)

default_args = {
    "owner": "brain-works-gov",
    "retries": 2,
    "retry_delay": timedelta(minutes=5),
}


@dag(
    dag_id="obrasgov_pipeline",
    description="Ingestão Obrasgov.br (Bronze) -> Silver -> Gold (dbt via Cosmos)",
    schedule="@daily",
    start_date=datetime(2026, 1, 1),
    catchup=False,
    default_args=default_args,
    tags=["obrasgov", "bronze", "silver", "gold", "dbt"],
)
def obrasgov_pipeline():
    wait_for_postgres = SqlSensor(
        task_id="wait_for_postgres",
        conn_id=POSTGRES_CONN_ID,
        sql="SELECT 1",
        poke_interval=10,
        timeout=300,
        mode="poke",
    )

    @task(task_id="ingest_obrasgov")
    def ingest_obrasgov() -> dict[str, int]:
        from ingestion.endpoints import ENDPOINTS
        from ingestion.runner import run

        return run(sorted(ENDPOINTS))

    build_silver_schema = SQLExecuteQueryOperator(
        task_id="build_silver_schema",
        conn_id=POSTGRES_CONN_ID,
        sql=(SQL_SILVER_DIR / "001_create_schema.sql").read_text(encoding="utf-8"),
    )

    load_silver = SQLExecuteQueryOperator(
        task_id="load_silver",
        conn_id=POSTGRES_CONN_ID,
        sql=(SQL_SILVER_DIR / "002_transform_load.sql").read_text(encoding="utf-8"),
    )

    dbt_snapshot = DbtSnapshotLocalOperator(
        task_id="dbt_snapshot_projeto_situacao",
        project_dir=DBT_PROJECT_DIR,
        profile_config=profile_config,
        select=["snap_projeto_situacao"],
    )

    dbt_gold = DbtTaskGroup(
        group_id="dbt_gold",
        project_config=ProjectConfig(DBT_PROJECT_DIR),
        profile_config=profile_config,
        execution_config=execution_config,
        render_config=render_config,
        operator_args={"install_deps": False},
    )

    wait_for_postgres >> ingest_obrasgov() >> build_silver_schema >> load_silver
    load_silver >> [dbt_snapshot, dbt_gold]


obrasgov_pipeline()
