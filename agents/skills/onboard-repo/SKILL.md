---
name: onboard-repo
description: >-
  Scaffold agent metadata into a repo for Claude Code and Cursor alike —
  AGENTS.md, a CLAUDE.md that imports it, .cursorignore, a uv central venv,
  .gitignore entries, and pre-commit. Use when the user runs /onboard-repo or
  /initp, starts work in an unfamiliar repo, or asks to set up project config,
  init a project, or scaffold agent files.
argument-hint: "[project-name]"
arguments: [project_name]
allowed-tools: Bash(git:*), Bash(uv:*), Bash(pre-commit:*), Read, Grep, Glob, Write
---

# onboard-repo — make a repo ready to work in

## Instructions

1. **Detect the root and the stack.**
   ```bash
   git rev-parse --show-toplevel
   ```
   Then identify what this repo actually is by looking for: `pyproject.toml`,
   `build.sbt`, `dbt_project.yml`, `databricks.yml`, `Chart.yaml`, `*.tf`,
   `package.json`, `.gitlab-ci.yml`.

2. **Read before writing.** Skim the README, the CI config, and the largest
   source directory. The generated `AGENTS.md` must describe *this* repo, not a
   generic template — that is the whole point of the file.

3. **Create only what is missing.** Never overwrite without asking.

   | File | Contents |
   |------|----------|
   | `AGENTS.md` | build/test/lint commands, architecture in 5 lines, conventions that differ from my global defaults, gotchas — start from `$DOTFILES/agents/templates/AGENTS.md.template` |
   | `CLAUDE.md` | the single line `@AGENTS.md`, so Claude Code reads the same file Cursor does |
   | `.cursorignore` | `$DOTFILES/agents/templates/cursorignore.template` |
   | `.gitignore` | ensure `.venv`, `.uv/`, `__pycache__/`, `.env`, `*.tfvars` are present |
   | `.pre-commit-config.yaml` | only if the repo has no linting story yet |

4. **Set up the Python environment** if this is a Python project:
   ```bash
   uvenv            # central venv in ~/.venvs, .venv symlink in the project
   uv sync          # if pyproject.toml exists
   ```
   Confirm `.venv` is a **symlink**, not a real directory — a real directory under
   OneDrive will corrupt.

5. **Report** what you created, what you skipped and why, and the three commands
   someone needs to build, test, and run this repo.

## AGENTS.md shape

```markdown
# <Project>

<One paragraph: what this does and who consumes its output.>

## Commands
- Install: `uv sync`
- Test: `uv run pytest`
- Lint: `uv run ruff check .`
- Run: `...`

## Architecture
<5 lines max. Where data enters, what transforms it, where it lands.>

## Conventions
<Only what differs from the global defaults in agents/AGENTS.md.>

## Gotchas
<The things that cost someone a day. Be specific.>
```

## Do not

- Do not write an `AGENTS.md` that only restates the global defaults — that is
  noise in every future context window.
- Do not commit the scaffolded files; leave them staged for review.
- Do not put secrets, hostnames, or internal IPs in any scaffolded file.
