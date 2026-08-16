---
name: de-code-review
description: >-
  Review data engineering and DevOps changes for correctness, idempotency,
  schema drift, cost, PII, and operational risk. Use when reviewing MRs, diffs,
  or when the user asks for a data-eng code review.
allowed-tools: Read, Grep, Glob, Bash(git diff:*), Bash(git log:*)
---

# Data Eng code review

## Severity

- **Critical** — must fix before merge (data loss, security, prod outage risk)
- **Suggestion** — should improve
- **Nice** — optional

## Checklist

- [ ] Logic correct; edge cases (nulls, late data, duplicates)
- [ ] Idempotent jobs / safe reruns
- [ ] Schema contract clear; evolution handled
- [ ] Partitions / file sizes / shuffle cost reasonable
- [ ] PII/secrets not logged or committed
- [ ] Observability (metrics, logs, alerts) adequate
- [ ] Infra/CI changes reversible; least privilege
- [ ] Tests or validation steps present

## Output format

Group findings by severity with file references and a short recommended fix.
End with a merge recommendation: approve / approve-with-nits / request-changes.
