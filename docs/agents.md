# Agents — one pack for Claude Code and Cursor

Everything lives in `agents/` and is written once. `scripts/link.sh` exposes it
to whichever agents are installed on the machine.

| Source | Claude Code | Cursor |
|--------|-------------|--------|
| `AGENTS.md` | `~/.claude/CLAUDE.md` (link) | `~/.cursor/rules/00-agents.mdc` (rendered with `alwaysApply`) |
| `skills/<name>/` | `~/.claude/skills/<name>` | `~/.cursor/skills/<name>`, plus `~/.cursor/rules/skill-<name>.mdc` (rendered) for skills with `paths:` |
| `subagents/*.md` | `~/.claude/agents/` | `~/.cursor/agents/` |
| `hooks/*.py` | `~/.claude/hooks/`, wired in `claude/settings.json` | `~/.cursor/hooks/`, wired in `cursor/hooks.json` |
| `claude/settings.json`, `statusline.sh` | `~/.claude/` | — |
| `mcp-servers.json` | replayed by `scripts/mcp-install.sh` | — |

Links are per entry, so anything else in `~/.claude/skills` or `~/.cursor` (agent
runtime state, Cursor's `skills-cursor/`, plugin-synced skills) is left alone.

If Cursor does not pick up `~/.cursor/rules/00-agents.mdc` as a global rule,
paste `AGENTS.md` into Cursor Settings → Rules; the doctor prints this hint.

## Skills

18 skills in the shared `SKILL.md` format. Language rules (Python, shell, SQL,
Terraform, …) live here rather than in `AGENTS.md`, so they load only when a
matching file is touched. Claude Code does that via `paths:`; Cursor ignores
`paths:`, so `link.sh` renders each such skill as a glob-scoped Cursor rule
(`skill-<name>.mdc`). One source, both hosts. Generated files carry a marker and
are the only ones `link.sh` ever rewrites or removes.

| Skill | Auto-activates on |
|-------|-------------------|
| `python` | `**/*.py`, `pyproject.toml` |
| `shell` | `**/*.sh`, `**/*.bash`, `**/*.zsh`, `.zshrc` |
| `pyspark-etl` | `**/*.py`, `**/*.scala` |
| `sql-oracle` | `**/*.sql`, `**/*.ddl`, `**/*.dml` |
| `yaml-helm` | `**/*.yml`, `**/*.yaml`, `Chart.yaml`, `values*.yaml` |
| `docker-image` | `Dockerfile*`, `compose*.yml` |
| `databricks-job` | `databricks.yml`, `*.job.json` |
| `terraform-module` | `**/*.tf`, `**/*.tfvars`, `**/*.hcl` |
| `dbt-model` | `models/**/*.sql`, `dbt_project.yml`, `schema.yml` |

Invoked by name: `sql-lineage`, `runbook`, `adr`, `onboard-repo`, `azure-ops`,
`aks-debug`, `gitlab-mr`, `jira-confluence`, `de-code-review`.

`onboard-repo` scaffolds a repo for both agents: `AGENTS.md`, a `CLAUDE.md`
containing `@AGENTS.md`, and `.cursorignore`.

## Subagents

| Agent | Use |
|-------|-----|
| `sql-reviewer` | SQL, dbt, Spark transformations — correctness, performance, data safety |
| `k8s-debugger` | Failing workloads on AKS/Rancher. Read-only; proposes commands |
| `pipeline-reviewer` | ETL changes — idempotency, schema drift, cost, PII, retries |

## Hooks

Three scripts. Each reads the payload, checks `hook_event_name` (Cursor's
events start with `before`), and answers in that host's protocol. The patterns
live in `lib/guards.py`; the host plumbing in `lib/hookio.py`.

| Script | Claude Code event | Cursor event | Behaviour |
|--------|-------------------|--------------|-----------|
| `guard-shell.py` | `PreToolUse` / Bash | `beforeShellExecution` | `deny` catastrophic, `ask` destructive |
| `guard-read.py` | `PreToolUse` / Read | `beforeReadFile` | `deny` key material, `ask` credential files, allow `.example` |
| `guard-prompt.py` | `UserPromptSubmit` | `beforeSubmitPrompt` | block high-confidence secrets, warn on weaker matches |

On Claude Code's allow path `guard-shell.py` emits **nothing** — an explicit
`permissionDecision: "allow"` would skip the normal permission prompt.
`UserPromptSubmit` has no "ask", so a hard match exits 2 to block.

`guard-shell.py` also treats the path arguments of reading commands (`cat`,
`grep`, `cp`, `sed`, `< file`, `curl -d @file`, …) as file reads, because the Read
hook and `Read(...)` permission rules never see a Bash call. A hook `ask` wins
over the `Bash(cat:*)` allow rule.

## Permissions (Claude Code)

`claude/settings.json` holds allow/ask/deny rules. Path rules in **user**
settings anchor to `~/.claude/` unless prefixed, so they use `//**/...` or `~/...`.
Only `Read(...)` and `Edit(...)` path rules are enforced.

## MCP (Claude Code)

User-scope MCP servers live in `~/.claude.json`, which also holds OAuth state, so
it cannot be symlinked. `agents/mcp-servers.json` is the manifest and
`scripts/mcp-install.sh` replays it. Credentials are `${VAR}` references
resolved from `~/.zshrc.local`.

## Cursor CLI

`agents/cursor/cli-config.json.example` holds the Cursor CLI allowlist; copy it
to `~/.cursor/cli-config.json` (copied, not linked, because Cursor rewrites it).

## Testing a change

```bash
uvx pytest -q tests          # patterns + both hosts' hook protocols

echo '{"hook_event_name":"PreToolUse","tool_input":{"command":"rm -fr /"}}' \
  | python3 agents/hooks/guard-shell.py
echo '{"hook_event_name":"beforeShellExecution","command":"rm -fr /"}' \
  | python3 agents/hooks/guard-shell.py
```
