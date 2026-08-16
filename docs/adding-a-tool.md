# Extending the setup

Everything here is designed so that adding something new is a file drop, not an
edit to a central registry.

## Add a CLI tool

```bash
scripts/new-module.sh k6                    # shared — both machines
scripts/new-module.sh vault --profile work  # work machine only
```

That writes a module from a template with the house pattern already in place.
Fill it in:

```zsh
# shared/zsh/.config/zsh/modules/k6.zsh
command -v k6 &>/dev/null || return 0        # guard: missing tool must not error

eval "$(k6 completion zsh)" 2>/dev/null || true

export K6_OUT="${K6_OUT:-json=results.json}"

alias k6r='k6 run'

k6smoke() { k6 run --vus 1 --duration 30s "${1:?script.js}"; }
```

Then add the package and reload:

```bash
echo 'brew "k6"' >> shared/Brewfile         # or work/Brewfile
./install.sh bootstrap
reload
```

`.zshrc` globs `modules/*.zsh` — no registration step. Profile modules go in
`<profile>/zsh/.config/zsh/profile.d/` and load **after** shared modules, so they
can override.

### Rules for a module

- **Always guard** on the binary: `command -v <tool> &>/dev/null || return 0`.
  A machine without the tool must still open a clean shell.
- **Never hardcode `/opt/homebrew`** — use `${HOMEBREW_PREFIX}`. The work laptop
  is Apple Silicon today; the fallback matters for anything else.
- **No credentials.** Non-secret defaults only; secrets go in sops.
- Numbered prefixes (`10-`, `20-`) control load order within `profile.d/`.

## Add a Python CLI

```bash
echo "sqlglot" >> shared/uv-tools.txt
./install.sh bootstrap
```

Installed with `uv tool install` into `~/.local/bin`, isolated from every project
venv. dbt adapters are special-cased: any `dbt-*` line is installed **into** the
`dbt-core` tool with `--with`, so a single `dbt` binary knows about every adapter.

## Add an npm CLI

```bash
echo "@redocly/cli" >> shared/npm-tools.txt
./install.sh bootstrap
```

## Add an agent skill

```bash
scripts/new-skill.sh incident-review          # both packs
scripts/new-skill.sh spark-tuning --claude    # Claude Code only
```

Both agents read the same `SKILL.md` format. The **directory name** is the
invocation name (`/incident-review`), not the `name:` frontmatter field.

Useful frontmatter:

```yaml
---
name: spark-tuning
description: >-
  What it does. Use when <the words a user would actually type>.
paths: ["**/*.py", "**/*.scala"]        # auto-activate on matching files
allowed-tools: Bash(spark-submit:*), Read, Grep
---
```

`paths:` is how the old Cursor `.mdc` glob scoping ports over — the skill loads
itself when you touch a matching file instead of waiting to be invoked.

Skills are picked up on the next agent session. No relink: `skills/` is already
symlinked.

## Add an agent subagent (Claude Code)

Drop a file in `personal/claude/.claude/agents/<name>.md`:

```markdown
---
name: cost-reviewer
description: Reviews infra changes for cost impact. Use before applying Terraform.
tools: Read, Grep, Glob, Bash
model: inherit
---

You review infrastructure changes for cost...
```

## Add a safety rule

Both agent packs share `shared/agent-lib/guards.py`. Add a pattern there and it
takes effect in Claude Code **and** Cursor:

```python
ASK_PATTERNS = [
    ...
    (r"az\s+sql\s+db\s+delete\b", "deletes an Azure SQL database"),
]
```

Verify:

```bash
python3 -c "
import sys; sys.path.insert(0,'shared/agent-lib')
from guards import classify_command
print(classify_command('az sql db delete --name prod'))"
```

## Add an MCP server (Claude Code)

Edit `personal/mcp-servers.json`, then:

```bash
scripts/mcp-install.sh --dry-run    # see the commands
scripts/mcp-install.sh              # apply
claude mcp list                     # verify
```

Reference credentials as `${VAR}` — resolved from the sops-loaded environment,
never written into the config.

## Add a file-header language

1. Drop a template in `shared/templates/headers/<lang>.<ext>.tmpl` using the
   placeholders `{{FILE}}`, `{{DATE}}`, `{{AUTHOR}}`, `{{EMAIL}}`, `{{PROJECT}}`.
2. Map the extension in `shared/agent-lib/headers.py` → `EXT_TEMPLATE`.

Both agents pick it up — the template directory and the mapping are shared.

## Add a machine

See [secrets.md](secrets.md#one-time-setup-per-machine). Short version:
`./install.sh secrets` → paste the public key into `.sops.yaml` →
`scripts/secrets.sh rekey` → commit → pull.

If it is a third *kind* of machine (not personal/work), add a profile:

1. `mkdir -p newprofile/{zsh/.config/zsh/profile.d,git,secrets}`
2. Add `newprofile` to `VALID` in `scripts/profile.sh`
3. Add a case to `PROFILE_PKGS` in `scripts/link.sh`
4. Add a `creation_rules` entry in `.sops.yaml`
