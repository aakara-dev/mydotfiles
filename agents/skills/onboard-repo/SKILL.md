---
name: onboard-repo
description: Scaffold project agent files — AGENTS.md (+ CLAUDE.md import), .agent-identity.json, .cursorignore, uv venv, .gitignore entries. Use for /onboard-repo or when asked to set up a repo for agentic work.
argument-hint: "[project-name]"
arguments: [project_name]
allowed-tools: Bash(git rev-parse:*), Bash(git ls-files:*), Bash(uv sync:*), Read, Grep, Glob, Write
---

# onboard-repo

One project file serves every tool: `AGENTS.md` (Cursor, Codex and others read it natively),
and `CLAUDE.md` contains only `@AGENTS.md` so Claude Code imports the same text.

1. **Detect** root (`git rev-parse --show-toplevel`) and stack: `pyproject.toml`, `*.tf`,
   `Chart.yaml`, `Dockerfile`, `azure.yaml` (azd), `.gitlab-ci.yml`, `.github/workflows/`, `package.json`.
2. **Read before writing**: README, CI config, the main source dir. AGENTS.md describes
   *this* repo — real commands you saw in CI or the Makefile, not a template.
3. **Create only what's missing**; never overwrite without asking:

   | File | Contents |
   |------|----------|
   | `AGENTS.md` | ≤ 40 lines: purpose, build/test/lint/plan commands, layout, conventions that differ from the global defaults, gotchas |
   | `CLAUDE.md` | the single line `@AGENTS.md` |
   | `.agent-identity.json` | `{"project": "<name>"}` (author/email come from git config) |
   | `.cursorignore` | copy of `$DOTFILES/agents/templates/cursorignore.template` |
   | `.gitignore` | ensure `.venv`, `.uv/`, `__pycache__/`, `.env`, `*.tfvars`, `.terraform/` |

4. **Python projects**: `uvenv` then `uv sync`; confirm `.venv` is a symlink.
5. **Report** what was created, what was skipped and why, and the commands to build/test/run.

## AGENTS.md skeleton
```markdown
# <Project>
<One paragraph: what it does, who consumes it, where it deploys.>

## Commands
- Setup / Test / Lint / Plan-or-build: `<exact commands from CI>`

## Layout
<≤ 5 lines: entry points, modules/charts/stacks, environments.>

## Conventions & gotchas
<Only what differs from the global AGENTS.md, plus things that cost someone a day.>
```

Don't restate the global defaults, don't commit for the user, and never put secrets,
hostnames or internal IPs in scaffolded files.
