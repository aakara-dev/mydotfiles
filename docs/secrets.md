# Secrets

Secrets (JIRA/Confluence tokens, cloud API keys, DB passwords, etc.) do **not**
live in this repo — not plaintext, not encrypted. Nothing to init, key, or
rotate as part of this dotfiles setup.

## Where they live instead

`~/.zshrc.local` — a plain file outside the repo, loaded last by `.zshrc`
(see the load order comment at the top of `shared/zsh/.zshrc`). It is never
symlinked, never tracked, and `.gitignore`/pre-commit both refuse any `*.env`
file that tries to sneak into a commit.

```bash
# ~/.zshrc.local
export JIRA_BASE_URL="https://yourorg.atlassian.net"
export JIRA_USER_EMAIL="you@example.com"
export JIRA_API_TOKEN="..."
export CONFLUENCE_BASE_URL="https://yourorg.atlassian.net/wiki"
export CONFLUENCE_API_TOKEN="..."

export DATABRICKS_HOST="..."
export DATABRICKS_TOKEN="..."
```

Reference variables **by name** everywhere else (shell modules, MCP manifests,
CLAUDE.md) — never write a value into a tracked file.

## New machine

There's no per-machine setup step. Clone the repo, run `./install.sh`, and
paste your credentials into that machine's `~/.zshrc.local`.

## MCP servers

`personal/mcp-servers.json` references `${VAR}`, resolved from the environment
when `claude mcp add-json` runs / the server starts. The shell that launches
Claude Code needs those vars set — i.e. `~/.zshrc.local` must be sourced,
which it is by default on every interactive shell.

## Guardrails still in place

- `.gitignore` blocks `*.env`, `secrets.env`, `**/secrets/*.env`.
- `gitleaks` (pre-commit) catches `glpat-`, GitHub tokens, Azure client
  secrets, JWTs and PEM blocks.
- `scripts/hooks/no-plaintext-env.sh` (pre-commit) rejects any staged `.env`.
- Both agent packs (Claude Code, Cursor) refuse to read `.env`, `*.pem`,
  kubeconfigs, `~/.ssh/id_*`, `~/.aws/credentials`, and block credentials
  pasted into a prompt.
- `./install.sh doctor` sweeps the working tree for plaintext credential
  patterns.
