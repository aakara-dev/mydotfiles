# Extending the setup

Adding something is a file drop, not an edit to a central registry.

## Add a CLI tool

```bash
scripts/new-module.sh k6
```

That writes `home/zsh/.config/zsh/modules/k6.zsh` from a template. Fill it in:

```zsh
command -v k6 &>/dev/null || return 0        # guard: missing tool must not error

_cached_source k6 k6 completion zsh       # cached; reruns only after an upgrade
export K6_OUT="${K6_OUT:-json=results.json}"
alias k6r='k6 run'
```

Then add the package and reload:

```bash
echo 'brew "k6"' >> Brewfile              # every machine
echo 'brew "k6"' >> ~/.Brewfile.local     # or just this one
./install.sh bootstrap
reload
```

`.zshrc` globs `modules/*.zsh`, so there is nothing to register. A module only
one machine needs belongs in that machine's `~/.zshrc.local`.

### Rules for a module

- **Always guard** on the binary: `command -v <tool> &>/dev/null || return 0`.
  A machine without the tool must still open a clean shell.
- **Never hardcode `/opt/homebrew`**. Use `${HOMEBREW_PREFIX}`.
- **No credentials.** Non-secret defaults only; secrets go in `~/.zshrc.local`.
- **Never fork on every start.** Use `_cached_source <bin> <cmd…>` instead of
  `eval "$(tool completion zsh)"` / `source <(…)`; the cache lives in
  `~/.cache/zsh` and is regenerated when the binary is newer.

## Add a Python CLI

```bash
echo "sqlglot" >> packages/uv-tools.txt
./install.sh bootstrap
```

Installed with `uv tool install` into `~/.local/bin`, isolated from project
venvs. Any `dbt-*` line is installed **into** the `dbt-core` tool with `--with`,
so a single `dbt` binary knows every adapter.

## Add a repo-owned script

A script that lives in this repo rather than on PyPI or Homebrew, such as
`tools/filetree/`:

```bash
mkdir tools/mytool && $EDITOR tools/mytool/mytool.sh    # .sh or .py, with a shebang
# add "mytool:tools/mytool/mytool.sh" to TOOLS in scripts/link.sh
./install.sh link                                       # chmod +x, then ~/.local/bin/mytool
```

For a Python script with dependencies, use a `#!/usr/bin/env -S uv run --script`
shebang and inline `# /// script` metadata, so it needs no venv.

## Add an npm CLI

```bash
echo "@redocly/cli" >> packages/npm-tools.txt
./install.sh bootstrap
```

## Add an agent skill

```bash
scripts/new-skill.sh incident-review
./install.sh link                  # exposes the new directory to each agent
```

One copy in `agents/skills/`, read by both Claude Code and Cursor. The
**directory name** is the invocation name (`/incident-review`).

```yaml
---
name: spark-tuning
description: >-
  What it does. Use when <the words a user would actually type>.
paths: ["**/*.py", "**/*.scala"]        # Claude Code: auto-activate on matching files
allowed-tools: Bash(spark-submit:*), Read, Grep   # Claude Code only
---
```

## Add a subagent

Drop `agents/subagents/<name>.md`, then `./install.sh link`:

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

Add a pattern to `agents/lib/guards.py` and a case to `tests/test_guards.py`. It
takes effect in both agents at once.

```python
ASK_PATTERNS = [
    ...
    (r"az\s+sql\s+db\s+delete\b", "deletes an Azure SQL database"),
]
```

```bash
uvx pytest -q tests
```

## Add an MCP server (Claude Code)

Edit `agents/mcp-servers.json`, then:

```bash
scripts/mcp-install.sh --dry-run    # see the commands
scripts/mcp-install.sh              # apply
claude mcp list                     # verify
```

Reference credentials as `${VAR}`, set in `~/.zshrc.local`.

## Add a machine

Clone, `./install.sh`, then fill in `~/.gitconfig.local`, `~/.zshrc.local` and
optionally `~/.Brewfile.local` (starting points in `examples/`).
