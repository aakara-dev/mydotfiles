---
name: pyspark-etl
description: Design and tune PySpark/Delta ETL — partitioning, skew, merges, ABFS paths. Use for Spark, Databricks or Delta Lake work.
---

# PySpark ETL

## Workflow

1. Clarify source/target (format, path, partition keys, SLA).
2. Sketch read → transform → write with schema enforcement.
3. Choose write mode: overwrite partition, append, or Delta merge.
4. Add observability: row counts, schema print (debug), structured logs.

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
