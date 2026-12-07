from datetime import timedelta
from pathlib import Path

import pendulum
from airflow.decorators import dag, task
from airflow.operators.python import get_current_context
from airflow.providers.trino.hooks.trino import TrinoHook


P = Path("/opt/hw3/sql")


@dag(
    dag_id="hw3_shop",
    schedule="@daily",
    start_date=pendulum.datetime(2026, 3, 1, tz="UTC"),
    end_date=pendulum.datetime(2026, 7, 11, tz="UTC"),
    catchup=True,
    max_active_runs=1,
)
def hw3_shop():
    @task(retries=2, retry_delay=timedelta(seconds=20))
    def staging():
        s = (P / "staging.sql").read_text(encoding="utf-8")
        TrinoHook(trino_conn_id="trino_shop").run(s, split_statements=True)

    @task(retries=2, retry_delay=timedelta(seconds=20))
    def intermediate():
        s = (P / "intermediate.sql").read_text(encoding="utf-8")
        TrinoHook(trino_conn_id="trino_shop").run(s, split_statements=True)

    @task(retries=2, retry_delay=timedelta(seconds=20))
    def facts():
        d = get_current_context()["ds"]
        s = (P / "facts.sql").read_text(encoding="utf-8")
        TrinoHook(trino_conn_id="trino_shop").run(s.replace("{{ ds }}", d), split_statements=True)

    @task(retries=2, retry_delay=timedelta(seconds=20))
    def dimensions():
        s = (P / "dimensions.sql").read_text(encoding="utf-8")
        TrinoHook(trino_conn_id="trino_shop").run(s, split_statements=True)

    @task(retries=2, retry_delay=timedelta(seconds=20))
    def check():
        d = get_current_context()["ds"]
        s = (P / "check_day.sql").read_text(encoding="utf-8")
        r = TrinoHook(trino_conn_id="trino_shop").get_records(s.replace("{{ ds }}", d))
        if r:
            raise ValueError(f"Нарушения за {d}: {r}")

    staging() >> intermediate() >> facts() >> dimensions() >> check()


hw3_shop()
