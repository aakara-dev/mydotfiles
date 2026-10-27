---
name: shell
description: >-
  Bash and zsh script conventions. Loads when editing .sh, .bash or .zsh files.
paths: ["**/*.sh", "**/*.bash", "**/*.zsh", "**/.zshrc"]
---

# Shell

- `#!/usr/bin/env bash` and `set -euo pipefail` for scripts.
- Quote variables: `"${var}"`. Arrays over unquoted word splitting.
- `$(...)` not backticks. Probe with `command -v`, not `which`.
- `cmd && ok || err` swallows failures and defeats `set -e` — use `if`.
- Must pass `shellcheck` and `shfmt -i 2 -ci`. shellcheck does not parse zsh;
  check zsh files with `zsh -n`.
- In zsh startup files never fork per shell start: `_cached_source <bin> <cmd…>`
  instead of `eval "$(tool init zsh)"`.
