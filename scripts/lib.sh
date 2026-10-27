#!/usr/bin/env bash
# Shared helpers, sourced by the other scripts. Not meant to be run directly.
# shellcheck disable=SC2034  # colours are used by the sourcing scripts

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

YELLOW=$'\033[1;33m'
GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
BOLD=$'\033[1m'
NC=$'\033[0m'
TILDE='~' # replacement text for ${var/#$HOME/$TILDE}; a literal ~ would expand

info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }
err() { printf '%s[err]%s   %s\n' "$RED" "$NC" "$*" >&2; }

# An agent counts as installed if its CLI is on PATH, its app is present, or it
# has already created its config directory. DOTFILES_AGENTS="claude cursor"
# (or "none") overrides detection — for tests, or to link before first launch.
has_claude() {
  if [[ -n "${DOTFILES_AGENTS:-}" ]]; then
    [[ " $DOTFILES_AGENTS " == *" claude "* ]]
    return
  fi
  command -v claude >/dev/null || [[ -d "$HOME/.claude" ]]
}
has_cursor() {
  if [[ -n "${DOTFILES_AGENTS:-}" ]]; then
    [[ " $DOTFILES_AGENTS " == *" cursor "* ]]
    return
  fi
  command -v cursor >/dev/null || [[ -d /Applications/Cursor.app || -d "$HOME/.cursor" ]]
}
