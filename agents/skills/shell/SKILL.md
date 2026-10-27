---
name: shell
description: Bash/zsh scripting rules — strict mode, quoting, shellcheck/shfmt. Loads when editing .sh/.bash/.zsh files.
paths: ["**/*.sh", "**/*.bash", "**/*.zsh", "**/.zshrc"]
---

# Shell

- Scripts: `#!/usr/bin/env bash` and `set -euo pipefail`.
- Quote every expansion (`"${var}"`); arrays over word splitting; `$(...)` not backticks.
- Probe with `command -v`, not `which`.
- `cmd && ok || err` is not if/else — it hides failures and defeats `set -e`. Use `if`.
- Idempotent: safe to re-run; `mkdir -p`, check before create/delete.
- Verify: `shellcheck <file>` and `shfmt -i 2 -ci -d <file>` (zsh files: `zsh -n <file>`, shellcheck doesn't parse zsh).
