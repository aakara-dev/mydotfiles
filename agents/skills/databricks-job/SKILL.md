---
name: databricks-job
description: Databricks jobs, workflows and asset bundles via the Databricks CLI. Use when working with databricks.yml or Databricks jobs/clusters.
paths: ["**/databricks.yml", "**/databricks.yaml", "**/*.job.json"]
allowed-tools: Bash(databricks bundle validate:*), Bash(databricks jobs list:*), Bash(databricks jobs get:*), Bash(databricks clusters list:*), Read, Grep, Glob, Edit, Write
---

# Databricks job

## Workflow

1. Prefer Databricks Asset Bundles / repo-as-source over one-off UI edits when possible.
2. Use `databricks` CLI for workspace, jobs, and bundles (`databricks bundle validate|deploy|run`).
3. Parameterize jobs (catalog, schema, env); separate dev/staging/prod targets.
4. Pin runtime versions; size clusters to workload (autoscaling with caps).
5. Store secrets in Databricks secret scopes; reference by name only.

## Useful commands

```bash
databricks auth profiles
databricks workspace list /
databricks jobs list
databricks bundle validate
databricks bundle deploy -t dev
```

## Checklist

- [ ] Job idempotent and restart-safe
- [ ] Libraries / wheels declared
- [ ] Permissions / service principal noted
- [ ] No secrets in notebook cells or job JSON
