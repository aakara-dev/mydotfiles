---
name: initp
description: >-
  Bootstrap project Cursor metadata (AGENTS.md, .cursorignore, .cursor/identity.json,
  optional local rules) into the current repo. Use when the user runs /initp, asks to
  scaffold .cursor files, init project Cursor config, or add AGENTS.md / .cursorignore
  for Data Eng / DevOps repos.
---

# initp — init project Cursor metadata

## Instructions

1. Detect project root (`git rev-parse --show-toplevel` or cwd).
2. Resolve identity from `~/.cursor/identity.json` (fallback defaults).
3. Set `project` to git root basename unless user overrides.
4. Create only missing files (do not overwrite without asking):

| File | Source |
|------|--------|
| `AGENTS.md` | `$DOTFILES/shared/templates/AGENTS.md.template` |
| `.cursorignore` | `$DOTFILES/shared/templates/cursorignore.template` |
| `.cursor/identity.json` | author/email + `"project": "<name>"` |
| `.cursor/rules/project-local.mdc` | thin stub if missing |

5. Summarize what was created and how to invoke global skills (`/pyspark-etl`, etc.).

## identity.json shape

```json
{
  "author": "Rajnish.Kumar",
  "email": "rajnish.kumar@iqvia.com",
  "project": "<repo-basename>",
  "date_format": "%b %d, %H:%M:%S"
}
```

## project-local.mdc stub

```markdown
---
description: Project-specific agent notes
alwaysApply: true
---

# Project local

- Add repo-specific commands, paths, and constraints here.
```

## Do not

- Overwrite existing `AGENTS.md` / `.cursorignore` without confirmation.
- Put secrets in scaffolded files.
- Touch `~/.cursor/skills-cursor`.
