#!/usr/bin/env bash
# dotfiles installer.
#
#   ./install.sh --profile personal        full install for the personal M3
#   ./install.sh --profile work            full install for the work M4
#   ./install.sh                           full install, profile auto-detected
#   ./install.sh --check                   dry run — report only, change nothing
#
#   ./install.sh bootstrap                 packages only
#   ./install.sh link                      symlinks only
#   ./install.sh macos                     macOS defaults only
#   ./install.sh secrets                   set up the age key
#   ./install.sh mcp                       apply the MCP manifest (personal only)
#   ./install.sh doctor                    health check
#
# Steps abort on failure. That is deliberate: the previous version used
# `cmd && ok || err`, which swallowed every non-zero exit and reported success.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DOTFILES="$DOTFILES_DIR"

YELLOW=$'\033[1;33m'; GREEN=$'\033[0;32m'; RED=$'\033[0;31m'
BOLD=$'\033[1m'; NC=$'\033[0m'
info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }
err() { printf '%s[err]%s   %s\n' "$RED" "$NC" "$*" >&2; }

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

usage() { sed -n '2,20p' "$0" | sed 's/^# \?//'; }

PROFILE=""
CHECK=0
STEP=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      PROFILE="${2:-}"
      shift
      ;;
    --profile=*) PROFILE="${1#*=}" ;;
    --check | check) CHECK=1 ;;
    -h | --help)
      usage
      exit 0
      ;;
    bootstrap | link | macos | secrets | mcp | doctor | all) STEP="$1" ;;
    *)
      err "Unknown argument: $1"
      usage
      exit 1
      ;;
  esac
  shift
done

# ── Profile ───────────────────────────────────────────────────────────────────
if [[ -n "$PROFILE" ]]; then
  bash "$DOTFILES_DIR/scripts/profile.sh" set "$PROFILE" >/dev/null
else
  PROFILE="$(bash "$DOTFILES_DIR/scripts/profile.sh" print)"
fi
export DOTFILES_PROFILE="$PROFILE"

banner
printf '  %sprofile%s  %s\n' "$BOLD" "$NC" "$PROFILE"
printf '  %srepo%s     %s\n\n' "$BOLD" "$NC" "$DOTFILES_DIR"

# ── Check mode ────────────────────────────────────────────────────────────────
if [[ "$CHECK" == 1 ]]; then
  info "Dry run — nothing will be modified."
  echo
  bash "$DOTFILES_DIR/scripts/profile.sh" explain
  echo
  if command -v brew >/dev/null; then
    for f in "$DOTFILES_DIR/shared/Brewfile" "$DOTFILES_DIR/$PROFILE/Brewfile"; do
      [[ -f "$f" ]] || continue
      info "brew bundle check: ${f#"$DOTFILES_DIR"/}"
      brew bundle check --file="$f" || info "  (missing packages — bootstrap will install them)"
    done
  else
    info "Homebrew not installed — bootstrap will install it."
  fi
  echo
  info "Simulating symlinks…"
  bash "$DOTFILES_DIR/scripts/link.sh" --profile "$PROFILE" --simulate
  echo
  info "Run without --check to apply."
  exit 0
fi

# ── Steps ─────────────────────────────────────────────────────────────────────
run_step() {
  case "$1" in
    bootstrap) bash "$DOTFILES_DIR/scripts/bootstrap.sh" --profile "$PROFILE" ;;
    link) bash "$DOTFILES_DIR/scripts/link.sh" --profile "$PROFILE" ;;
    macos) bash "$DOTFILES_DIR/scripts/macos.sh" ;;
    secrets) bash "$DOTFILES_DIR/scripts/secrets.sh" init ;;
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

    1. Set up secrets (first machine, or a new one):
         ./install.sh secrets          # generates this machine's age key
       Then paste the printed public key into .sops.yaml and run:
         scripts/secrets.sh rekey

    2. Add your secret values:
         scripts/secrets.sh edit shared
         scripts/secrets.sh edit $PROFILE

EOF

if [[ "$PROFILE" == "personal" ]]; then
  cat <<EOF
    3. Wire up MCP servers for Claude Code:
         ./install.sh mcp

EOF
fi

cat <<EOF
    4. Verify everything:
         ./install.sh doctor

    5. Reload your shell:
         exec zsh

EOF
