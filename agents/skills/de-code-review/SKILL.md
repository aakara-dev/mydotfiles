---
name: de-code-review
description: Review a diff or MR for data/DevOps risk. Use when asked to review changes before merge.
allowed-tools: Read, Grep, Glob, Bash(git diff:*), Bash(git log:*), Bash(glab mr diff:*), Bash(gh pr diff:*)
---

# Change review (router)

1. Get the diff (`git diff <base>...HEAD`, `glab mr diff`, `gh pr diff`) and classify the files.
2. Delegate, in parallel when both apply:
   - SQL / dbt / Spark transforms → `sql-reviewer` subagent
   - Pipelines, job definitions, orchestration → `pipeline-reviewer` subagent
   - Terraform / Helm / Dockerfiles / CI → review inline against the `terraform`, `k8s-helm`, `docker`, `gitlab-ci` skills
3. Merge the results: **Critical** (data loss, security, outage) · **Suggestion** · **Nit**, each with `path:line` and a concrete fix.
4. End with approve / approve-with-nits / request-changes. Only report findings you can point to in the diff.
