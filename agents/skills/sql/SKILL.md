---
name: sql
description: Review and write SQL (ANSI, Oracle, Postgres, Databricks) for correctness, safety and plan-aware performance. Use when writing or reviewing queries, DDL or DML.
---

# SQL

- ANSI SQL first; dialect features (Oracle, Databricks) only when needed — name the dialect.
- No `SELECT *` in production jobs; filter with predicates that can use indexes/partitions.
- Bind variables always; never concatenate untrusted input.
- `DELETE`/`UPDATE` without `WHERE` is a bug — flag it. Large changes: batch or partition.
- Check the plan (`EXPLAIN PLAN` / `EXPLAIN`) before claiming a rewrite is faster.
- Lint with `sqlfluff lint --dialect <dialect>` when available.
