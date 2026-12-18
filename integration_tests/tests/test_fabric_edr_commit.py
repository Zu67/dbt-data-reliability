"""Regression tests for Elementary-data/elementary#2436.

On dbt-fabric 1.12, insert_rows(should_commit=true) called adapter.commit()
with no open transaction and aborted the on-run-end hook. replace_table_data
truncated inside a real transaction and rolled back unless committed.
"""

import json

import pytest
from dbt_project import DbtProject


@pytest.mark.only_on_targets(["fabric", "sqlserver"])
def test_insert_rows_should_commit_and_replace_table_data(
    test_id: str, dbt_project: DbtProject
):
    table_name = test_id.replace("[", "_").replace("]", "_")

    write_result = dbt_project.dbt_runner.run_operation(
        "elementary_tests.test_fabric_edr_commit",
        macro_args={"table_name": table_name},
    )
    assert write_result, (
        "run_operation returned no output — insert_rows(should_commit=true) "
        "or replace_table_data likely failed (the dbt-fabric 1.12 commit error)"
    )
    write_data = json.loads(write_result[0])

    assert write_data["trancount_after_insert"] == 0, (
        "insert_rows(should_commit=true) left a transaction open: "
        f"{write_data['trancount_after_insert']}"
    )
    assert write_data["trancount_after_replace"] == 0, (
        "replace_table_data left a transaction open: "
        f"{write_data['trancount_after_replace']}"
    )

    # New connection: rows must have survived the previous connection release
    # (an uncommitted truncate+insert would have been rolled back).
    read_result = dbt_project.dbt_runner.run_operation(
        "elementary_tests.test_fabric_edr_commit_read",
        macro_args={"table_name": table_name},
    )
    assert read_result, "run_operation returned no output when reading replaced rows"
    rows = json.loads(read_result[0])
    assert [row["id"] for row in rows] == [10, 20]
