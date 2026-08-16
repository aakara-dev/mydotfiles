# Cursor agent pack

Enterprise Cursor metadata for Data Engineering & DevOps: global rules, skills, hooks, and file-header templates.

Synced into `~/.cursor` by `scripts/link-cursor.sh` (does **not** touch `skills-cursor/`, `projects/`, `plans/`, or `managed/`).

## Install

```bash
# from ~/.mydotfiles
./scripts/link-cursor.sh
# or via normal link step
./install.sh link
```

Dry-run:

```bash
./scripts/link-cursor.sh --simulate
```

## What gets linked

| Path | Purpose |
|------|---------|
| `~/.cursor/skills/` | Personal skills (`/pyspark-etl`, `/aks-debug`, …) |
| `~/.cursor/rules/` | Always-on + glob-scoped `.mdc` rules |
| `~/.cursor/hooks.json` + `hooks/` | Headers, destructive-shell, secret guards |
| `~/.cursor/templates/` | Language file-header templates |
| `~/.cursor/identity.json` | Author / email / date format |
| `~/.cursor/cli-config.json` | Seeded **only if missing** from example |

## Identity & headers

New source files get headers like:

```python
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   load_eas_kz_dist_m.py
@Date           :   Aug 06, 11:56:56
@Author         :   Rajnish.Kumar
@MailTo         :   rajnish.kumar@iqvia.com
@Project        :   lion
"""
```

Resolution order: project `.cursor/identity.json` → `~/.cursor/identity.json` → git config → defaults.

Override per repo:

```json
{
  "author": "Rajnish.Kumar",
  "email": "rajnish.kumar@iqvia.com",
  "project": "lion",
  "date_format": "%b %d, %H:%M:%S"
}
```

## Skills

Invoke with `/skill-name` or `@skill-name`:

| Skill | Use |
|-------|-----|
| `initp` | Add `AGENTS.md`, `.cursorignore`, project identity |
| `file-header` | Manual header fix/regenerate |
| `pyspark-etl` | Spark ETL design/tuning |
| `databricks-job` | Jobs / bundles / CLI |
| `aks-debug` | AKS / Rancher kubectl debug |
| `gitlab-mr` | GitLab Dedicated MRs via `glab` |
| `azure-ops` | Safe `az` workflows |
| `docker-image` | Multi-stage / uv images |
| `sql-oracle` | SQL review |
| `jira-confluence` | Tickets & doc outlines |
| `yaml-helm` | Manifest/Helm hardening |
| `de-code-review` | Data-eng review checklist |

## Project scaffold

In any repo:

```text
/initp
```

Creates `AGENTS.md`, `.cursorignore`, `.cursor/identity.json`, and a thin `project-local.mdc` if missing.

## Hooks

- `afterFileEdit` — prepend missing file headers
- `beforeShellExecution` — deny catastrophic cmds; ask on destructive cloud/K8s/git
- `beforeReadFile` — ask before reading likely secret paths
- `beforeSubmitPrompt` — ask if prompt looks like pasted secrets

User hooks run from `~/.cursor/`; restart Cursor / agent session after first install.
