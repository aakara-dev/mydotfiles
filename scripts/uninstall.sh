#!/usr/bin/env bash
# Back out of the dotfiles setup.
#
#   scripts/uninstall.sh --links          remove the symlinks, keep packages
#   scripts/uninstall.sh --packages       remove packages not in any Brewfile
#   scripts/uninstall.sh --all            both
#   scripts/uninstall.sh --dry-run …      show what would happen
#
# Never touches: ~/.venvs, ~/.zshrc.local, ~/.ssh, Claude Code / Cursor runtime
# state, or any *.bak.* file created during install.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

DRY_RUN=0
DO_LINKS=0
DO_PACKAGES=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --links) DO_LINKS=1 ;;
    --packages) DO_PACKAGES=1 ;;
    --all)
      DO_LINKS=1
      DO_PACKAGES=1
      ;;
    -h | --help)
      sed -n '2,12p' "$0" | sed 's/^# \?//'
      exit 0
      ;;
  esac
done

if ((DO_LINKS == 0 && DO_PACKAGES == 0)); then
  sed -n '2,12p' "$0" | sed 's/^# \?//'
  exit 1
fi

((DRY_RUN)) && echo "DRY RUN — nothing will be changed."
echo

if ((DO_LINKS)); then
  echo "── Removing symlinks ──"
  if ((DRY_RUN)); then
    bash "$DOTFILES_DIR/scripts/link.sh" --unlink --simulate
  else
    bash "$DOTFILES_DIR/scripts/link.sh" --unlink
    echo
    echo "Your pre-install files were saved as *.bak.* and are still there:"
    find "$HOME" -maxdepth 2 -name '*.bak.[0-9]*' 2>/dev/null | sed "s|$HOME|  ~|" | head -20
    echo
    echo "Restore one with:  mv ~/.zshrc.bak.<stamp> ~/.zshrc"
  fi
  echo
fi

if ((DO_PACKAGES)); then
  echo "── Homebrew cleanup ──"
  echo "This removes every formula and cask NOT listed in:"
  echo "  Brewfile, ~/.Brewfile.local"
  echo

  # brew bundle honours only one --file, so merge both into a single list.
  merged="$(mktemp)"
  trap 'rm -f "$merged"' EXIT
  cat "$DOTFILES_DIR/Brewfile" >"$merged"
  if [[ -f "$HOME/.Brewfile.local" ]]; then cat "$HOME/.Brewfile.local" >>"$merged"; fi
  files=(--file="$merged")

  brew bundle cleanup "${files[@]}" || true

  if ((DRY_RUN == 0)); then
    echo
    read -r -p "Proceed with removal? [y/N] " reply
    if [[ "$reply" == [yY]* ]]; then
      brew bundle cleanup --force "${files[@]}"
      brew cleanup --prune=all
      echo "Homebrew cleaned."
    else
      echo "Aborted — nothing removed."
    fi
  fi
fi

echo
echo "Left untouched on purpose:"
echo "  ~/.venvs                       your central virtualenvs"
echo "  ~/.zshrc.local                 machine-local env, incl. credentials"
echo "  ~/.ssh                         never managed by this repo"
echo "  ~/.claude, ~/.cursor           agent runtime state and history"
