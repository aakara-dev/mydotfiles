#!/usr/bin/env bash
# -*- coding: utf-8 -*-
# =============================================================================
# @File           :   lib.sh
# @Date           :   Oct 27, 2026 10:50:35
# @Author         :   Aakara
# @MailTo         :   aakara.dev@gmail.com
# @Project        :   mydotfiles
# =============================================================================

# Shared helpers for install.sh and scripts/*. Source it; do not execute it.
#
# Machine choices live in ~/.config/dotfiles/machine.env (never committed):
#   DOTFILES_BUNDLES   space-separated brew/*.Brewfile names (+ extra/ opt-ins)
#   DOTFILES_RUNTIME   docker | rancher
#   DOTFILES_AI        claude | cursor | both
#   DOTFILES_IDENTITY  personal | work   (default git identity outside includeIf dirs)
#   CORP_CA_BUNDLE     optional path to a corporate root CA bundle

# shellcheck disable=SC2034  # colours/vars are used by the scripts that source this
DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
MACHINE_ENV="${MACHINE_ENV:-$HOME/.config/dotfiles/machine.env}"

YELLOW=$'\033[1;33m'
GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
BOLD=$'\033[1m'
NC=$'\033[0m'
TILDE='~' # replacement text for ${var/#$HOME/$TILDE}; a literal ~ would expand
info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }
err() { printf '%s[err]%s   %s\n' "$RED" "$NC" "$*" >&2; }

# A Jamf-enrolled Mac, or a home directory carrying an AD domain, is a work machine.
is_managed_mac() {
  [[ -d "/Library/Application Support/JAMF" ]] && return 0
  [[ "$HOME" == *@* ]] && return 0
  command -v profiles >/dev/null 2>&1 &&
    profiles status -type enrollment 2>/dev/null | grep -qi 'MDM enrollment: Yes'
}

# Print a machine.env with defaults chosen from auto-detection.
default_machine_env() {
  if is_managed_mac; then
    cat <<'EOF'
DOTFILES_BUNDLES="core tui azure k8s iac"
DOTFILES_RUNTIME=rancher
DOTFILES_AI=cursor
DOTFILES_IDENTITY=work
CORP_CA_BUNDLE=
EOF
  else
    cat <<'EOF'
DOTFILES_BUNDLES="core tui azure k8s iac"
DOTFILES_RUNTIME=docker
DOTFILES_AI=claude
DOTFILES_IDENTITY=personal
CORP_CA_BUNDLE=
EOF
  fi
}

# Create machine.env on first run (unless simulating), then load it.
load_machine_env() {
  local simulate="${1:-0}"
  if [[ ! -r "$MACHINE_ENV" ]]; then
    if [[ "$simulate" == 1 ]]; then
      if [[ -z "${DOTFILES_ENV_SHOWN:-}" ]]; then
        info "would create ${MACHINE_ENV/#$HOME/$TILDE} with detected defaults:"
        default_machine_env | sed 's/^/          /'
        export DOTFILES_ENV_SHOWN=1
      fi
      # shellcheck disable=SC1090
      source <(default_machine_env)
      return
    fi
    mkdir -p "$(dirname "$MACHINE_ENV")"
    default_machine_env >"$MACHINE_ENV"
    ok "created ${MACHINE_ENV/#$HOME/$TILDE} — edit it to change bundles, runtime or AI tool"
  fi
  # shellcheck disable=SC1090
  source "$MACHINE_ENV"
  DOTFILES_BUNDLES="${DOTFILES_BUNDLES:-core}"
  DOTFILES_RUNTIME="${DOTFILES_RUNTIME:-docker}"
  DOTFILES_AI="${DOTFILES_AI:-claude}"
  DOTFILES_IDENTITY="${DOTFILES_IDENTITY:-personal}"
  export DOTFILES_BUNDLES DOTFILES_RUNTIME DOTFILES_AI DOTFILES_IDENTITY CORP_CA_BUNDLE
}

uses_ai() { [[ "$DOTFILES_AI" == "$1" || "$DOTFILES_AI" == both ]]; }
has_bundle() { [[ " $DOTFILES_BUNDLES " == *" $1 "* ]]; }

# Every Brewfile this machine selects, in install order, plus Brewfile.local.
selected_brewfiles() {
  local b f
  for b in $DOTFILES_BUNDLES; do
    for f in "$DOTFILES_DIR/brew/$b.Brewfile" "$DOTFILES_DIR/brew/extra/$b.Brewfile"; do
      [[ -f "$f" ]] && echo "$f"
    done
  done
  echo "$DOTFILES_DIR/brew/runtime-$DOTFILES_RUNTIME.Brewfile"
  uses_ai claude && echo "$DOTFILES_DIR/brew/ai-claude.Brewfile"
  uses_ai cursor && echo "$DOTFILES_DIR/brew/ai-cursor.Brewfile"
  [[ -f "$DOTFILES_DIR/Brewfile.local" ]] && echo "$DOTFILES_DIR/Brewfile.local"
  return 0
}

# Concatenate the selected Brewfiles into one temp file (for check/cleanup).
combined_brewfile() {
  local out f
  out="$(mktemp -t brewfile)"
  while IFS= read -r f; do
    [[ -f "$f" ]] && cat "$f" >>"$out"
  done < <(selected_brewfiles)
  echo "$out"
}
