#!/usr/bin/env bash
# Scaffold a new zsh tool module.
#
#   scripts/new-module.sh <tool>                  shared module (both machines)
#   scripts/new-module.sh <tool> --profile work   profile-only module
#
# Modules in shared/zsh/.config/zsh/modules/ are auto-discovered by .zshrc —
# there is no registry to update. Drop the file in, run `reload`, done.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

TOOL="${1:?Usage: $0 <tool-name> [--profile personal|work]}"
shift || true

PROFILE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      PROFILE="${2:-}"
      shift
      ;;
    --profile=*) PROFILE="${1#*=}" ;;
  esac
  shift
done

if [[ -n "$PROFILE" ]]; then
  DEST="$DOTFILES_DIR/$PROFILE/zsh/.config/zsh/profile.d/50-$TOOL.zsh"
else
  DEST="$DOTFILES_DIR/shared/zsh/.config/zsh/modules/$TOOL.zsh"
fi

if [[ -e "$DEST" ]]; then
  echo "Already exists: ${DEST#"$DOTFILES_DIR"/}" >&2
  exit 1
fi

mkdir -p "$(dirname "$DEST")"
cat >"$DEST" <<EOF
# $TOOL.zsh — $TOOL configuration
#
# Auto-loaded by ~/.zshrc. Guard everything on the binary being present so a
# machine without $TOOL installed still starts a clean shell.

command -v $TOOL &>/dev/null || return 0

# ── Completions ───────────────────────────────────────────────────────────────
# Pick whichever form $TOOL supports and delete the rest:
# eval "\$($TOOL completion zsh)" 2>/dev/null || true
# source "\${HOMEBREW_PREFIX:-/opt/homebrew}/share/zsh/site-functions/_$TOOL" 2>/dev/null || true

# ── Environment ───────────────────────────────────────────────────────────────
# Non-secret defaults only. Credentials belong in the sops-encrypted env —
# add them with: secrets edit shared
# export ${TOOL:u}_CONFIG="\$XDG_CONFIG_HOME/$TOOL/config"

# ── Aliases ───────────────────────────────────────────────────────────────────
# alias ${TOOL:0:1}='$TOOL'

# ── Functions ─────────────────────────────────────────────────────────────────
# ${TOOL}-something() {
#   local arg="\${1:?Usage: ${TOOL}-something <arg>}"
#   $TOOL ... "\$arg"
# }
EOF

echo "Created ${DEST#"$DOTFILES_DIR"/}"
echo
echo "Next:"
echo "  1. Edit it:            \$EDITOR ${DEST#"$DOTFILES_DIR"/}"
echo "  2. Add the package to: ${PROFILE:-shared}/Brewfile"
echo "  3. Load it:            reload"
