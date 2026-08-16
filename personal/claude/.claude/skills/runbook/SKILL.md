---
name: runbook
description: >-
  Write operational runbooks and incident playbooks for pipelines, clusters, and
  services — symptoms, diagnosis commands, remediation, and rollback. Use when the
  user asks for a runbook, playbook, on-call doc, troubleshooting guide, or
  "what do I do when X breaks".
allowed-tools: Read, Grep, Glob, Write, Edit, Bash(kubectl get:*), Bash(kubectl describe:*), Bash(az:*), Bash(databricks:*)
---

# runbook

A runbook is read at 3am by someone who did not build the system. Optimise for
that reader: copy-pasteable commands, no prose they have to interpret, and an
explicit stopping point.

## Template

```markdown
# Runbook: <service or pipeline name>

**Owner:** <team>  ·  **Escalation:** <who, and after how long>
**Dashboards:** <links>  ·  **Source:** <repo path>

## What this does
Two sentences. What breaks downstream if it stays broken.

## Symptoms
| Alert / symptom | Likely cause | Go to |
|---|---|---|
| Job fails with `X` | ... | §1 |

## 1. <Failure mode>

### Diagnose
```bash
# every command copy-pasteable, with the expected output described
kubectl -n airflow get pods -l app=scheduler
```
Expect: all pods `Running`. If any are `CrashLoopBackOff`, go to §1.2.

### Remediate
```bash
...
```

### Verify
How you know it actually worked — a specific query, metric, or row count.

### Rollback
The exact command to undo the remediation, if it makes things worse.

## Escalate when
- <specific condition>, or after <N> minutes without recovery.
- Contact: <role/rota>, not a named individual.

## Known false alarms
Things that look like this failure but are not.
```

## Rules

- **Every command is copy-pasteable** with real resource names, not `<placeholder>`
  where a concrete value is knowable.
- **State expected output.** "Run `kubectl get pods`" is useless without "expect
  all Running".
- **Always include rollback.** A runbook that can only go forward is a trap.
- **Escalation is a role, not a person.** People change teams.
- **Never embed credentials.** Reference the secret by name and where it lives.
- Say explicitly when to stop and escalate rather than keep trying.

## Do not

- Do not write aspirational steps for tooling that is not installed.
- Do not include a destructive command without stating its blast radius on the
  same line.
