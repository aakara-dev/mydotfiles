#!/usr/bin/env bash
# Find packages installed with a bare `brew install` that no selected Brewfile lists.
#
#   scripts/drift.sh            list them (exit 3 if any, so doctor can warn)
#   scripts/drift.sh --adopt    append them all to Brewfile.local (this machine only)
#
# To share one with every machine, move its line into a brew/*.Brewfile and commit.
# To remove the rest: ./install.sh fresh (backs up first).
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$DOTFILES_DIR/scripts/lib.sh"
load_machine_env
command -v brew >/dev/null || {
  err "brew not found"
  exit 1
}
export HOMEBREW_NO_AUTO_UPDATE=1

combined="$(combined_brewfile)"
trap 'rm -f "$combined"' EXIT

# stdin: installed names (tap formulae come as tap/name). Compared by short name.
not_listed() {
  local listed name
  listed="$(brew bundle list "$1" --file="$combined" 2>/dev/null | sed 's|.*/||')"
  while IFS= read -r name; do
    [[ -n "$name" ]] || continue
    grep -qxF "${name##*/}" <<<"$listed" || echo "$name"
  done
}

formulae="$(brew leaves --installed-on-request | not_listed --formula)"
casks="$(brew list --cask -1 | not_listed --cask)"

if [[ -z "$formulae$casks" ]]; then
  ok "No drift: every installed package is in a selected Brewfile."
  exit 0
fi

info "Installed but not in any selected Brewfile:"
[[ -z "$formulae" ]] || sed 's/^/          brew  /' <<<"$formulae"
[[ -z "$casks" ]] || sed 's/^/          cask  /' <<<"$casks"

if [[ "${1:-}" == --adopt ]]; then
  local_file="$DOTFILES_DIR/Brewfile.local"
  {
    echo "# adopted by scripts/drift.sh on $(date +%F)"
    [[ -z "$formulae" ]] || sed 's/.*/brew "&"/' <<<"$formulae"
    [[ -z "$casks" ]] || sed 's/.*/cask "&"/' <<<"$casks"
  } >>"$local_file"
  ok "Appended to ${local_file#"$DOTFILES_DIR"/}. Delete lines you don't want; move shared ones into brew/*.Brewfile."
  exit 0
fi

echo
echo "  Keep them on this machine:   ./install.sh drift --adopt   (writes Brewfile.local)"
echo "  Keep one everywhere:         add its line to a brew/*.Brewfile and commit"
echo "  Remove the rest:             ./install.sh fresh            (backs up first)"
echo "  Next time, install with:     bi <pkg>  or  bi -b <bundle> <pkg>  (installs and records)"
exit 3
