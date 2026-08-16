---
name: dbt-model
description: >-
  Write, test, and document dbt models — staging/intermediate/mart layering,
  incremental strategies, tests, and generated docs. Use when working in a dbt
  project, editing models/ or schema.yml, or when the user mentions dbt, marts,
  staging models, or incremental builds.
paths: ["**/models/**/*.sql", "**/dbt_project.yml", "**/schema.yml", "**/sources.yml"]
allowed-tools: Bash(dbt:*), Bash(sqlfluff:*), Read, Grep, Glob, Edit, Write
---

# dbt-model

## Layering

| Layer | Naming | Materialization | Purpose |
|-------|--------|-----------------|---------|
| staging | `stg_<source>__<entity>` | view | rename, cast, no joins, no business logic |
| intermediate | `int_<entity>__<verb>` | ephemeral/view | reusable joins and reshaping |
| marts | `fct_<entity>` / `dim_<entity>` | table/incremental | what the business queries |

One staging model per source table. Never `ref()` across marts into staging.

## Rules

- **Always `ref()` and `source()`.** A hardcoded table name breaks the DAG and the
  lineage graph.
- **Every model gets a `schema.yml` entry** with a description and at least one
  test. A model with no tests is untrusted data.
- **Primary keys**: `unique` + `not_null` on the grain column, always.
- **Incremental models** need an explicit `unique_key` and an `is_incremental()`
  guard:

  ```sql
  {{ config(materialized='incremental', unique_key='order_id',
            incremental_strategy='merge', on_schema_change='fail') }}

  select * from {{ ref('stg_orders') }}
  {% if is_incremental() %}
    where updated_at > (select coalesce(max(updated_at), '1900-01-01') from {{ this }})
  {% endif %}
  ```

  `on_schema_change='fail'` is deliberate — silent schema drift in a mart is worse
  than a failed run.

- **No `SELECT *`** in marts. Enumerate columns so schema changes are visible in
  the diff.
- **CTEs over subqueries**, named for what they contain. Import CTEs at the top,
  logic in the middle, one final `select`.

## Workflow

```bash
dbt parse                    # fast syntax/ref check
dbt compile --select <model> # inspect the generated SQL before running
dbt build --select +<model>  # build the model and everything it depends on
dbt test --select <model>
sqlfluff lint models/
dbt docs generate && dbt docs serve
```

`dbtdeps <model>` in the shell shows upstream and downstream in one command.

## Do not

- Do not run `dbt run --full-refresh` on a large incremental model without saying
  what it will cost and how long it will take.
- Do not add a test that cannot fail (e.g. `not_null` on a generated surrogate key).
- Do not put business logic in staging.
