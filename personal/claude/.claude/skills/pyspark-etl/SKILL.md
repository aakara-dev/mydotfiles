---
name: pyspark-etl
description: >-
  Design and optimize PySpark ETL jobs including partitioning, skew handling,
  Delta Lake merges, and ABFS paths. Use when building or tuning Spark/PySpark
  pipelines, ETL jobs, or data lake transforms.
paths: ["**/*.py", "**/*.scala"]
---

# PySpark ETL

## Workflow

1. Clarify source/target (format, path, partition keys, SLA).
2. Sketch read → transform → write with schema enforcement.
3. Choose write mode: overwrite partition, append, or Delta merge.
4. Add observability: row counts, schema print (debug), structured logs.
5. Include standard Python file header on new modules.

## Defaults

- Prefer DataFrame API; broadcast only small dimensions.
- Partition output by high-cardinality business keys used in queries.
- ABFS: `abfss://container@account.dfs.core.windows.net/path`
- Avoid `collect()` / `toPandas()` on large frames.
- Secrets via env / Databricks secrets / Key Vault refs — never hardcode.

## Checklist

- [ ] Explicit schema or schema evolution policy
- [ ] Idempotent write strategy
- [ ] Partition columns documented
- [ ] Shuffle / skew considered
- [ ] No secrets in code
