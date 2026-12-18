{# Exercise the dbt-fabric 1.12 commit path: insert_rows(should_commit=true)
   used to raise "Tried to commit transaction ... does not have one open!"
   because default__edr_commit called adapter.commit() with nothing open.
   replace_table_data must also commit so truncate+insert is not rolled back
   when the connection is released. #}
{% macro test_fabric_edr_commit(table_name) %}
    {% set elementary_database, elementary_schema = (
        elementary.get_package_database_and_schema()
    ) %}
    {% set relation = api.Relation.create(
        database=elementary_database,
        schema=elementary_schema,
        identifier=table_name,
        type="table",
    ) %}

    {% do dbt.drop_relation_if_exists(relation) %}
    {% do elementary.create_or_replace(false, relation, "select 1 as id") %}

    {% do elementary.insert_rows(
        relation,
        [{"id": 2}],
        should_commit=true,
        chunk_size=elementary.get_config_var("dbt_artifacts_chunk_size"),
    ) %}
    {# A second commit with nothing open must not raise either. #}
    {% do elementary.edr_commit() %}

    {% set trancount_after_insert = elementary.agate_to_dicts(
        elementary.run_query("select @@TRANCOUNT as trancount")
    )[0]["trancount"] %}

    {% do elementary.replace_table_data(relation, [{"id": 10}, {"id": 20}]) %}

    {% set trancount_after_replace = elementary.agate_to_dicts(
        elementary.run_query("select @@TRANCOUNT as trancount")
    )[0]["trancount"] %}

    {% do return(
        {
            "trancount_after_insert": trancount_after_insert,
            "trancount_after_replace": trancount_after_replace,
        }
    ) %}
{% endmacro %}


{% macro test_fabric_edr_commit_read(table_name) %}
    {% set elementary_database, elementary_schema = (
        elementary.get_package_database_and_schema()
    ) %}
    {% set relation = api.Relation.create(
        database=elementary_database,
        schema=elementary_schema,
        identifier=table_name,
        type="table",
    ) %}

    {% set rows = elementary.agate_to_dicts(
        elementary.run_query("select id from " ~ relation ~ " order by id")
    ) %}
    {% do adapter.drop_relation(relation) %}
    {% do return(rows) %}
{% endmacro %}
