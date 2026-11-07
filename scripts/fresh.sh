#!/usr/bin/env bash
# Clean slate on a machine that already has Homebrew: remove every formula, cask
# and tap the selected Brewfiles (+ Brewfile.local) don't list, and every uv tool
# the uv manifests don't list. install.sh then runs bootstrap + link.
#
#   scripts/fresh.sh             preview, back up, confirm, remove
#   scripts/fresh.sh --dry-run   preview only
#
# Untouched: Homebrew itself, apps IT installed outside brew, ~/.venvs, your
# projects, app settings (no --zap), ~/.zshrc.local. Backup + restore command
# land in ~/.config/dotfiles/backups/.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$DOTFILES_DIR/scripts/lib.sh"
load_machine_env
apply_corp_ca
DRY_RUN=0
[[ "${1:-}" == --dry-run ]] && DRY_RUN=1

command -v brew >/dev/null || {
  info "No Homebrew yet — nothing to clean; bootstrap will set everything up."
  exit 0
}
export HOMEBREW_NO_AUTO_UPDATE=1
combined="$(combined_brewfile)"
trap 'rm -f "$combined"' EXIT

# ── Preview ───────────────────────────────────────────────────────────────────
info "Homebrew packages not in the selected Brewfiles (would be removed):"
preview="$(brew bundle cleanup --file="$combined" 2>&1 | grep -vE '^(Would remove: |Run `brew bundle cleanup)' || true)"
if grep -qvE '^Would (uninstall|untap|`brew cleanup`)' <<<"$preview"; then
  sed 's/^/          /' <<<"$preview"
  brew_extra=1
else
  echo "          (none)"
  brew_extra=0
fi

# uv tools to keep: manifest names without extras/versions; dbt adapters live
# inside the dbt-core tool, so they are not tools of their own.
keep_uv() {
  local m line
  for m in "$DOTFILES_DIR/brew/uv-tools.txt" "$DOTFILES_DIR/brew/extra/uv-tools.txt"; do
    [[ "$m" == */extra/* ]] && ! has_bundle data && continue
    [[ -f "$m" ]] || continue
    while IFS= read -r line; do
      line="${line%%#*}"
      line="$(echo "$line" | xargs)"
      line="${line%%[=<>[]*}"
      [[ -n "$line" ]] && echo "$line"
    done <"$m"
  done
}
uv_extra=()
if command -v uv >/dev/null; then
  keep="$(keep_uv)"
  while IFS= read -r t; do
    [[ -n "$t" ]] || continue
    grep -qxF "$t" <<<"$keep" || uv_extra+=("$t")
  done < <(uv tool list 2>/dev/null | awk '!/^-/ {print $1}')
fi
info "uv tools not in the manifests (would be removed): ${uv_extra[*]:-(none)}"

if ((brew_extra == 0 && ${#uv_extra[@]} == 0)); then
  ok "Already clean."
  exit 0
fi
echo
echo "  To keep some: ./install.sh drift --adopt, delete the lines you don't want"
echo "  from Brewfile.local, then re-run this."
((DRY_RUN)) && exit 0

is_admin || info "Removing apps from /Applications needs admin — elevate (JIT) first, or some casks will fail."
read -r -p "Type 'yes' to back up and remove the above: " reply
[[ "$reply" == yes ]] || {
  info "Aborted — nothing removed."
  exit 1
}

# ── Backup, then remove ───────────────────────────────────────────────────────
backups="$HOME/.config/dotfiles/backups"
stamp="$(date +%Y%m%d%H%M%S)"
mkdir -p "$backups"
brew bundle dump --file="$backups/Brewfile.$stamp"
command -v uv >/dev/null && uv tool list >"$backups/uv-tools.$stamp.txt" 2>/dev/null
ok "Backup: ${backups/#$HOME/$TILDE}/Brewfile.$stamp  (restore: brew bundle --file=<that>)"

((brew_extra)) && { brew bundle cleanup --force --file="$combined" || info "some removals failed (admin needed?) — see above"; }
for t in "${uv_extra[@]}"; do
  uv tool uninstall "$t" >/dev/null 2>&1 && ok "  uv tool removed: $t" || info "  could not remove uv tool $t"
done
brew autoremove || true
ok "Clean. Bootstrap will now install the selected bundles."
