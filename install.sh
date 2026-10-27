#!/usr/bin/env bash
# dotfiles installer.
#
#   ./install.sh                full install: bootstrap → link → macos
#   ./install.sh --check        dry run — report only, change nothing
#
#   ./install.sh bootstrap      packages only (Brewfile, then ~/.Brewfile.local)
#   ./install.sh link           symlinks only
#   ./install.sh macos          macOS defaults only
#   ./install.sh mcp            apply the MCP manifest to Claude Code
#   ./install.sh doctor         health check
#
# There are no machine profiles. Anything specific to one laptop — casks,
# aliases, credentials — lives in ~/.Brewfile.local and ~/.zshrc.local, which
# are never committed. See examples/ for starting points.
#
# Steps abort on failure. That is deliberate: the previous version used
# `cmd && ok || err`, which swallowed every non-zero exit and reported success.
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/scripts/lib.sh"
export DOTFILES="$DOTFILES_DIR"

banner() {
  cat <<'EOF'

  ██████╗  ██████╗ ████████╗███████╗██╗██╗     ███████╗███████╗
  ██╔══██╗██╔═══██╗╚══██╔══╝██╔════╝██║██║     ██╔════╝██╔════╝
  ██║  ██║██║   ██║   ██║   █████╗  ██║██║     █████╗  ███████╗
  ██║  ██║██║   ██║   ██║   ██╔══╝  ██║██║     ██╔══╝  ╚════██║
  ██████╔╝╚██████╔╝   ██║   ██║     ██║███████╗███████╗███████║
  ╚═════╝  ╚═════╝    ╚═╝   ╚═╝     ╚═╝╚══════╝╚══════╝╚══════╝

EOF
}

usage() { sed -n '2,18p' "$0" | sed 's/^# \?//'; }

CHECK=0
STEP=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --check | check) CHECK=1 ;;
    -h | --help)
      usage
      exit 0
      ;;
    bootstrap | link | macos | mcp | doctor | all) STEP="$1" ;;
    *)
      err "Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
  shift
done

agents=()
has_claude && agents+=("claude")
has_cursor && agents+=("cursor")

banner
printf '  %srepo%s     %s\n' "$BOLD" "$NC" "$DOTFILES_DIR"
printf '  %sagents%s   %s\n\n' "$BOLD" "$NC" "${agents[*]:-none detected}"

# ── Check mode ────────────────────────────────────────────────────────────────
if [[ "$CHECK" == 1 ]]; then
  info "Dry run — nothing will be modified."
  echo
  if command -v brew >/dev/null; then
    for f in "$DOTFILES_DIR/Brewfile" "$HOME/.Brewfile.local"; do
      [[ -f "$f" ]] || continue
      info "brew bundle check: ${f/#$HOME/$TILDE}"
      brew bundle check --file="$f" || info "  (missing packages — bootstrap will install them)"
    done
  else
    info "Homebrew not installed — bootstrap will install it."
  fi
  echo
  info "Simulating symlinks…"
  bash "$DOTFILES_DIR/scripts/link.sh" --simulate
  echo
  info "Run without --check to apply."
  exit 0
fi

# ── Steps ─────────────────────────────────────────────────────────────────────
run_step() {
  case "$1" in
    bootstrap) bash "$DOTFILES_DIR/scripts/bootstrap.sh" ;;
    link) bash "$DOTFILES_DIR/scripts/link.sh" ;;
    macos) bash "$DOTFILES_DIR/scripts/macos.sh" ;;
    mcp) bash "$DOTFILES_DIR/scripts/mcp-install.sh" ;;
    doctor) bash "$DOTFILES_DIR/scripts/doctor.sh" ;;
    *)
      err "Unknown step: $1"
      exit 1
      ;;
  esac
}

if [[ -n "$STEP" && "$STEP" != "all" ]]; then
  info "Running step: $STEP"
  run_step "$STEP"
  ok "Done: $STEP"
  exit 0
fi

for step in bootstrap link macos; do
  echo
  info "── $step ─────────────────────────────────────────────"
  if ! run_step "$step"; then
    err "Step '$step' failed. Fix the error above and re-run:  ./install.sh $step"
    exit 1
  fi
  ok "Done: $step"
done

# ── Post-install guidance ─────────────────────────────────────────────────────
cat <<EOF

  ${GREEN}Install complete.${NC}

  Next steps:

    1. Machine-specific bits (never committed):
         ~/.zshrc.local       credentials, aliases   (see examples/zshrc.local.*)
         ~/.Brewfile.local    extra casks/formulae   (see examples/Brewfile.*)
         ~/.gitconfig.local   default git identity for this machine

EOF

if has_claude; then
  cat <<EOF
    2. Wire up MCP servers for Claude Code:
         ./install.sh mcp

EOF
fi

cat <<EOF
    3. Verify everything:
         ./install.sh doctor

    4. Reload your shell:
         exec zsh

EOF
