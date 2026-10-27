---
name: sql-oracle
description: >-
  Review and rewrite Oracle and SQL scripts for correctness, safety, and
  explain-plan minded performance. Use when editing .sql files, Oracle DDL/DML,
  or optimizing queries.
paths: ["**/*.sql", "**/*.ddl", "**/*.dml"]
---

# SQL / Oracle

## Workflow

1. Identify dialect (Oracle vs ANSI) and environment (OLTP vs warehouse).
2. Preserve transactional intent; prefer set-based logic over row-by-row.
3. Add predicates, avoid `SELECT *` in production paths.
4. Flag full scans / missing joins; suggest indexes only with evidence.

## Safety

- No string-concatenated dynamic SQL from untrusted input.
- Prefer bind variables.
- Large DML: batching, partitioning, and recoverable scripts.
- A `DELETE`/`UPDATE` without a `WHERE` clause is a bug — flag it.
- Check the plan (`EXPLAIN PLAN` / `EXPLAIN`) before claiming a rewrite is faster.

## Review checklist

- [ ] Correct filters and joins
- [ ] Idempotent or clearly one-shot
- [ ] Rollback / backup noted for destructive DDL
- [ ] No secrets in scripts
