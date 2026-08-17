# Agents — Claude Code and Cursor

Personal M3 runs **Claude Code**. Work M4 runs **Cursor**. The two packs are
separate, but the rules they enforce come from one place.

## Shared foundation

| What | Lives in | Used by |
|------|----------|---------|
| Destructive-command patterns | `shared/agent-lib/guards.py` | both |
| Secret-path patterns | `shared/agent-lib/guards.py` | both |
| Prompt credential detection | `shared/agent-lib/guards.py` | both |
| File-header rendering + identity | `shared/agent-lib/headers.py` | both |
| Header templates | `shared/templates/headers/` | both |

The hook scripts in each pack are thin protocol adapters — they translate their
host's JSON contract and delegate. A pattern added once is live in both.

Each hook finds the library by resolving its own real path through the stow
symlink back into the repo, so there is no `$DOTFILES` dependency at runtime.

## Claude Code (personal)

```
~/.claude/
├── CLAUDE.md          global instructions
├── settings.json      permissions + hooks + statusline
├── statusline.sh      model · dir · git · k8s ctx · venv
├── skills/            17 skills
├── agents/            3 subagents
└── hooks/             4 protocol adapters
```

### Hooks

| Event | Matcher | Script | Behaviour |
|-------|---------|--------|-----------|
| `PreToolUse` | `Bash` | `block-destructive.py` | `deny` catastrophic, `ask` destructive, silent otherwise |
| `PreToolUse` | `Read` | `secret-path-guard.py` | `ask`/`deny` on credential files; allows `.example` |
| `PostToolUse` | `Write` | `ensure-file-header.py` | prepends the standard header to new files |
| `UserPromptSubmit` | — | `secret-prompt-guard.py` | blocks pasted keys, warns on weaker matches |

On the allow path `block-destructive.py` deliberately emits **nothing** — an
explicit `permissionDecision: "allow"` would skip the normal permission prompt,
which is not what a safety hook should do.

`UserPromptSubmit` has no "ask" in its protocol, so it is binary: high-confidence
matches (PEM blocks, `glpat-`, `ghp_`, `dapi`, Azure `AccountKey=`) exit 2 and
block submission; weaker matches warn and continue.

### Permissions

`settings.json` carries the allow/ask/deny rules. Two things worth knowing:

- Path rules in **user** settings anchor to `~/.claude/` unless prefixed. The
  rules here use `//**/...` or `~/...` so they apply inside every project.
- Only `Read(...)` and `Edit(...)` path rules are enforced. `Write(...)` and
  `Glob(...)` rules are accepted but never checked.

### Skills

17, of which 11 came from the Cursor pack unchanged. Five are glob-scoped via
`paths:` and load themselves when you touch a matching file:

| Skill | Activates on |
|-------|--------------|
| `pyspark-etl` | `**/*.py`, `**/*.scala` |
| `sql-oracle` | `**/*.sql`, `**/*.ddl`, `**/*.dml` |
| `yaml-helm` | `**/*.yml`, `**/*.yaml`, `Chart.yaml`, `values*.yaml` |
| `docker-image` | `Dockerfile*`, `compose*.yml` |
| `databricks-job` | `databricks.yml`, `*.job.json` |
| `terraform-module` | `**/*.tf`, `**/*.tfvars`, `**/*.hcl` |
| `dbt-model` | `models/**/*.sql`, `dbt_project.yml`, `schema.yml` |

Invoked by name: `sql-lineage`, `runbook`, `adr`, `onboard-repo`, `azure-ops`,
`aks-debug`, `gitlab-mr`, `jira-confluence`, `de-code-review`, `file-header`.

### Subagents

| Agent | Use |
|-------|-----|
| `sql-reviewer` | SQL, dbt, Spark transformations — correctness, performance, data safety |
| `k8s-debugger` | Failing workloads on AKS/Rancher. Read-only; proposes commands |
| `pipeline-reviewer` | ETL changes — idempotency, schema drift, cost, PII, retries |

### MCP

User-scope MCP servers live in `~/.claude.json`, which also holds OAuth state and
per-project trust — so it cannot be symlinked. `personal/mcp-servers.json` is the
version-controlled manifest and `scripts/mcp-install.sh` replays it:

```bash
scripts/mcp-install.sh --list
scripts/mcp-install.sh
```

Credentials are `${VAR}` references resolved from the environment — set them
in `~/.zshrc.local`.

## Cursor (work)

```
~/.cursor/
├── hooks.json         4 hook registrations
├── hooks/             4 protocol adapters -> shared/agent-lib
├── rules/             17 .mdc rules
├── skills/            17 skills
└── identity.json      work identity for headers
```

Rules always applied: `00-core`, `10-file-headers`, `secrets-safety`.
Glob-scoped: python-uv, pyspark-databricks, scala-spark, sql-oracle, yaml-k8s,
docker, gitlab-ci, react, shell, terraform, dbt, docs.
Manual: azure, jira.

`work/cursor-cli-config.json.example` holds the Cursor CLI allowlist; copy it to
`~/.cursor/cli-config.json` (it is copied, not linked, because Cursor rewrites it).

Cursor-managed directories — `skills-cursor/`, `projects/`, `plans/`,
`managed/` — are left alone. Only the curated paths are symlinked.

## Identity

Headers and commits resolve identity per-directory, so the same machine can
produce both:

1. repo `.agent-identity.json`
2. `git config user.name`/`user.email` **evaluated inside the repo** — which
   means the `includeIf` rules in `~/.gitconfig` decide
3. `~/.config/dotfiles/identity.json`
4. built-in defaults

```gitconfig
[includeIf "gitdir:~/onedrive/"]  path = ~/.gitconfig-work
[includeIf "gitdir:~/dev/"]       path = ~/.gitconfig-personal
```

So a file created under `~/onedrive/` gets the work header, one under `~/dev/`
gets the personal header, on either machine, with no configuration.

## Testing a change

```bash
# guard patterns
python3 -c "
import sys; sys.path.insert(0,'shared/agent-lib')
from guards import classify_command, classify_path, classify_prompt
print(classify_command('terraform destroy'))
print(classify_path('~/.ssh/id_ed25519'))
print(classify_prompt('token glpat-xxxxxxxxxxxxxxxxxxxx'))"

# hook end-to-end
echo '{"tool_name":"Bash","tool_input":{"command":"rm -rf /"}}' \
  | python3 personal/claude/.claude/hooks/block-destructive.py

# header rendering
echo '{"tool_name":"Write","tool_input":{"file_path":"/tmp/x.py"}}' \
  | python3 personal/claude/.claude/hooks/ensure-file-header.py
```
