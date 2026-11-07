#!/usr/bin/env bash
# dotfiles installer — one config for every Mac; per-machine choices live in
# ~/.config/dotfiles/machine.env (created on first run from auto-detection).
#
#   ./install.sh                 bootstrap packages + link configs
#   ./install.sh --check         dry run: show machine.env, missing packages, planned links
#   ./install.sh bootstrap       packages only (Homebrew bundles + uv/npm tools)
#   ./install.sh link            symlinks only
#   ./install.sh update          git pull, then bootstrap + link (keep machines in sync)
#   ./install.sh fresh           remove brew/uv packages no Brewfile lists, then install (--check: preview)
#   ./install.sh drift           list packages installed outside the Brewfiles (--adopt: keep them)
#   ./install.sh mcp             apply the MCP manifest (when DOTFILES_AI includes claude)
#   ./install.sh macos           macOS defaults (opt-in; Jamf profiles may override)
#   ./install.sh doctor          health check
#   ./install.sh ca              rebuild the corporate CA bundle from the keychains
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DOTFILES="$DOTFILES_DIR"
# shellcheck source=scripts/lib.sh
source "$DOTFILES_DIR/scripts/lib.sh"

usage() { sed -n '2,16p' "$0" | sed 's/^# \?//'; }

CHECK=0
STEP=""
ADOPT=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --check | check) CHECK=1 ;;
    --adopt) ADOPT=1 ;;
    -h | --help)
      usage
      exit 0
      ;;
    bootstrap | link | macos | mcp | doctor | update | ca | fresh | drift) STEP="$1" ;;
    *)
      err "Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
  shift
done

load_machine_env "$CHECK"

printf '\n  %sdotfiles%s  %s\n' "$BOLD" "$NC" "$DOTFILES_DIR"
printf '  bundles  %s\n  runtime  %s   ai  %s   identity  %s\n\n' \
  "$DOTFILES_BUNDLES" "$DOTFILES_RUNTIME" "$DOTFILES_AI" "$DOTFILES_IDENTITY"

if [[ "$STEP" == fresh && "$CHECK" == 1 ]]; then
  exec bash "$DOTFILES_DIR/scripts/fresh.sh" --dry-run
fi

if [[ "$CHECK" == 1 ]]; then
  info "Dry run — nothing will be modified."
  if command -v brew >/dev/null; then
    combined="$(combined_brewfile)"
    if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --file="$combined" >/dev/null 2>&1; then
      ok "all selected Homebrew packages are installed"
    else
      info "missing packages (bootstrap will install them):"
      HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --verbose --file="$combined" 2>&1 |
        grep -E '^→' | sed 's/^/          /' || true
    fi
    rm -f "$combined"
  else
    info "Homebrew not installed — bootstrap will install it."
  fi
  echo
  bash "$DOTFILES_DIR/scripts/link.sh" --simulate
  exit 0
fi

run_step() {
  case "$1" in
    bootstrap) bash "$DOTFILES_DIR/scripts/bootstrap.sh" ;;
    link) bash "$DOTFILES_DIR/scripts/link.sh" ;;
    macos) bash "$DOTFILES_DIR/scripts/macos.sh" ;;
    mcp) bash "$DOTFILES_DIR/scripts/mcp-install.sh" ;;
    doctor) bash "$DOTFILES_DIR/scripts/doctor.sh" ;;
    drift) if [[ "$ADOPT" == 1 ]]; then bash "$DOTFILES_DIR/scripts/drift.sh" --adopt; else bash "$DOTFILES_DIR/scripts/drift.sh"; fi ;;
    ca) bash "$DOTFILES_DIR/scripts/ca-bundle.sh" "${CORP_CA_BUNDLE:-$DEFAULT_CA_BUNDLE}" ;;
  esac
}

if [[ "$STEP" == fresh ]]; then
  bash "$DOTFILES_DIR/scripts/fresh.sh" || exit 1
  STEP=""
fi

if [[ "$STEP" == update ]]; then
  # --ff-only: never create a merge on a machine; diverged clones need a human.
  apply_corp_ca
  git -C "$DOTFILES_DIR" pull --ff-only
  STEP=""
fi

if [[ -n "$STEP" ]]; then
  run_step "$STEP"
  exit 0
fi

for step in bootstrap link; do
  info "── $step ──────────────────────────────────────────────"
  if ! run_step "$step"; then
    err "Step '$step' failed. Fix the error above and re-run: ./install.sh $step"
    exit 1
  fi
  ok "Done: $step"
  echo
done

printf '  %sInstall complete.%s Next:\n' "$GREEN" "$NC"
echo "    1. Credentials (JIRA_API_TOKEN, ...) go in ~/.zshrc.local — machine-local, never committed."
echo "    2. Change bundles / runtime / AI tool: \$EDITOR ${MACHINE_ENV/#$HOME/$TILDE}, then ./install.sh"
if uses_ai claude; then
  echo "    3. Claude Code MCP servers: ./install.sh mcp"
fi
echo "    4. ./install.sh doctor, then: exec zsh"
