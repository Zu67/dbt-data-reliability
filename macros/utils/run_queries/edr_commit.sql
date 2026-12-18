{% macro edr_commit() %}
    {% do return(adapter.dispatch("edr_commit", "elementary")()) %}
{% endmacro %}

{% macro default__edr_commit() %} {% do adapter.commit() %} {% endmacro %}

{# Callers pass should_commit when their writes must be durable; this checks
   whether there is a transaction to commit. On dbt-sqlserver 1.12 both happen:
   Elementary's queries run with auto_begin=false and usually autocommit, leaving
   nothing open (adapter.commit() would raise), but an earlier auto_begin statement
   such as truncate_relation opens a real transaction that must be committed or it
   is rolled back. commit_if_open exists from dbt-sqlserver 1.11; older versions
   always have one open here. #}
{% macro sqlserver__edr_commit() %}
    {% if adapter.commit_if_open is defined %} {% do adapter.commit_if_open() %}
    {% else %} {% do adapter.commit() %}
    {% endif %}
{% endmacro %}

{# dbt-fabric has no parent adapter, so sqlserver__edr_commit is not in the
   search path, and dbt-fabric 1.12 has no commit_if_open. adapter.commit()
   raises when dbt has no open transaction. insert_rows uses execute_no_fetch
   (auto_begin false), so callers that pass should_commit still have nothing
   open. Issue the same conditional commit dbt-fabric uses in add_commit_query
   so a missing transaction is a no-op and an open one (e.g. after
   truncate_relation) is committed. Older dbt-fabric versions either
   autocommit or already have a transaction; both are safe. #}
{% macro fabric__edr_commit() %}
    {% do elementary.execute_no_fetch("IF @@TRANCOUNT > 0 COMMIT TRANSACTION") %}
{% endmacro %}
