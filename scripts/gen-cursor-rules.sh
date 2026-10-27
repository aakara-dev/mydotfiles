#!/usr/bin/env bash
# Render agents/AGENTS.md as Cursor's always-on rule, so both tools read one source.
#
#   scripts/gen-cursor-rules.sh                 write ~/.cursor/rules/00-core.mdc
#   scripts/gen-cursor-rules.sh <out-file>      write somewhere else (tests, --check)
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$DOTFILES_DIR/agents/AGENTS.md"
OUT="${1:-$HOME/.cursor/rules/00-core.mdc}"

mkdir -p "$(dirname "$OUT")"
# The old layout linked this path into the repo; replace such a link with a file.
if [[ -L "$OUT" && "$(readlink "$OUT")" == *"/.cursor/rules/"* ]]; then
  rm -f "$OUT"
fi
{
  printf -- '---\ndescription: Global agent instructions (generated from agents/AGENTS.md — do not edit)\nalwaysApply: true\n---\n\n'
  cat "$SRC"
} >"$OUT"
