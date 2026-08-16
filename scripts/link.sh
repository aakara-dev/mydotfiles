#!/usr/bin/env bash
# Symlink the shared layer plus the active profile's layer into $HOME.
#
#   scripts/link.sh                 link shared + <resolved profile>
#   scripts/link.sh --profile work  link a specific profile
#   scripts/link.sh --simulate      dry run — show what would change, touch nothing
#   scripts/link.sh --adopt         absorb existing files into the repo, then link
#   scripts/link.sh --unlink        remove the symlinks this script created
#
# WHY --no-folding IS LOAD-BEARING
#   Without it, stow "folds" a package by linking a whole directory —
#   ~/.config/zsh becomes one symlink into shared/. A second stow run from
#   personal/ or work/ then cannot contribute ~/.config/zsh/profile.d/ and
#   aborts with a conflict. --no-folding creates real directories and symlinks
#   only leaf files, so every layer can write into the same tree.
#
# ~/.ssh/config is deliberately NOT managed — it is machine-specific and holds
# internal hostnames. See ssh/config.template for the intended shape.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d%H%M%S)"

SIMULATE=0
ADOPT=0
UNLINK=0
PROFILE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --simulate | --dry-run) SIMULATE=1 ;;
    --adopt) ADOPT=1 ;;
    --unlink) UNLINK=1 ;;
    --profile)
      PROFILE="${2:-}"
      shift
      ;;
    --profile=*) PROFILE="${1#*=}" ;;
    -h | --help)
      sed -n '2,20p' "$0" | sed 's/^# \?//'
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
  shift
done

[[ -z "$PROFILE" ]] && PROFILE="$(bash "$DOTFILES_DIR/scripts/profile.sh" print)"

YELLOW=$'\033[1;33m'; GREEN=$'\033[0;32m'; RED=$'\033[0;31m'; NC=$'\033[0m'
TILDE='~'   # replacement text for ${var/#$HOME/$TILDE}; a literal ~ would expand
info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }
err() { printf '%s[err]%s   %s\n' "$RED" "$NC" "$*" >&2; }

command -v stow >/dev/null || {
  err "stow not found — run: ./install.sh bootstrap"
  exit 1
}

# ── Which packages does this profile get? ─────────────────────────────────────
SHARED_PKGS=(zsh git config)
case "$PROFILE" in
  personal) PROFILE_PKGS=(zsh git claude) ;;
  work) PROFILE_PKGS=(zsh git cursor) ;;
  *)
    err "Unknown profile '$PROFILE' (expected: personal, work)"
    exit 1
    ;;
esac

info "Profile: $PROFILE"
info "Shared packages : ${SHARED_PKGS[*]}"
info "Profile packages: ${PROFILE_PKGS[*]}"
echo

# ── Clear the way for stow ────────────────────────────────────────────────────
# stow refuses to touch anything it does not own, which covers two cases:
#
#   1. A real file (a hand-written ~/.zshrc). Back it up.
#   2. A symlink from a PREVIOUS dotfiles install pointing somewhere else
#      (e.g. ~/.zshrc -> ~/.mydotfiles/zsh/.zshrc from an older layout). stow
#      calls this "not owned by stow" and aborts the whole run. These are safe
#      to remove — the file they point at still exists in the old location.
#
# Symlinks that already point into THIS repo are left alone; stow owns them.
clear_conflicts() {
  local dir="$1"
  shift
  local pkg src rel dest resolved
  for pkg in "$@"; do
    [[ -d "$dir/$pkg" ]] || continue
    while IFS= read -r src; do
      rel="${src#"$dir/$pkg/"}"
      dest="$HOME/$rel"
      [[ -e "$dest" || -L "$dest" ]] || continue

      if [[ -L "$dest" ]]; then
        resolved="$(cd "$(dirname "$dest")" && realpath "$(readlink "$dest")" 2>/dev/null || true)"
        # Already ours — nothing to do.
        [[ "$resolved" == "$DOTFILES_DIR"/* ]] && continue
        if [[ "$SIMULATE" == 1 ]]; then
          info "  would replace stale link  ${dest/#$HOME/$TILDE} -> ${resolved:-<broken>}"
        else
          rm -f "$dest"
          info "  removed stale link  ${dest/#$HOME/$TILDE} (was -> ${resolved:-<broken>})"
        fi
        continue
      fi

      if [[ "$SIMULATE" == 1 ]]; then
        info "  would back up  ${dest/#$HOME/$TILDE} -> $(basename "$dest").bak.$STAMP"
      else
        mv "$dest" "$dest.bak.$STAMP"
        info "  backed up  ${dest/#$HOME/$TILDE} -> $(basename "$dest").bak.$STAMP"
      fi
    done < <(find "$dir/$pkg" -type f -not -name '.DS_Store')
  done
}

run_stow() {
  local dir="$1"
  shift
  local flags=(--no-folding --dir="$dir" --target="$HOME" --ignore='\.DS_Store')

  if [[ "$UNLINK" == 1 ]]; then
    flags+=(--delete)
  else
    flags+=(--restow)
  fi
  [[ "$SIMULATE" == 1 ]] && flags+=(--simulate --verbose=1)
  [[ "$ADOPT" == 1 && "$UNLINK" == 0 ]] && flags+=(--adopt)

  stow "${flags[@]}" "$@"
}

if [[ "$UNLINK" == 1 ]]; then
  info "Unlinking…"
  run_stow "$DOTFILES_DIR/$PROFILE" "${PROFILE_PKGS[@]}" || true
  run_stow "$DOTFILES_DIR/shared" "${SHARED_PKGS[@]}" || true
  rm -f "$HOME/.gitconfig-profile"
  ok "Unlinked. Backups matching *.bak.* were left in place."
  exit 0
fi

if [[ "$ADOPT" == 0 ]]; then
  info "Clearing conflicts (real files backed up, stale links removed)…"
  clear_conflicts "$DOTFILES_DIR/shared" "${SHARED_PKGS[@]}"
  clear_conflicts "$DOTFILES_DIR/$PROFILE" "${PROFILE_PKGS[@]}"
fi

info "Stowing shared…"
run_stow "$DOTFILES_DIR/shared" "${SHARED_PKGS[@]}"

info "Stowing ${PROFILE}…"
run_stow "$DOTFILES_DIR/$PROFILE" "${PROFILE_PKGS[@]}"

# ── Record where the repo lives ───────────────────────────────────────────────
# Lets .zshrc set $DOTFILES correctly regardless of where the clone sits, so you
# are not forced to clone to a specific path on every machine.
if [[ "$SIMULATE" == 0 ]]; then
  printf '%s\n' "$DOTFILES_DIR" >"$HOME/.dotfiles-path"
  ok "recorded repo path -> ~/.dotfiles-path"
else
  info "  would record repo path in ~/.dotfiles-path"
fi

# ── Profile-default git identity ──────────────────────────────────────────────
# ~/.gitconfig unconditionally includes ~/.gitconfig-profile; point it at the
# right persona for this machine. Directory-scoped includeIf rules still win.
if [[ "$SIMULATE" == 0 ]]; then
  ln -sfn "$HOME/.gitconfig-$PROFILE" "$HOME/.gitconfig-profile"
  ok "git identity default -> .gitconfig-$PROFILE"
else
  info "  would link ~/.gitconfig-profile -> ~/.gitconfig-$PROFILE"
fi

# ── ~/.zshrc.local seed ───────────────────────────────────────────────────────
# Machine-truly-local overrides. Never committed; prefer <profile>/zsh/profile.d
# for anything that should follow you to another laptop.
if [[ "$SIMULATE" == 0 && ! -f "$HOME/.zshrc.local" ]]; then
  cat >"$HOME/.zshrc.local" <<'EOF'
# ~/.zshrc.local — overrides unique to THIS machine. Never committed.
#
# Sourced last, so it wins over everything else. If a setting should follow you
# to your other laptop, put it in <profile>/zsh/.config/zsh/profile.d/ instead.
EOF
  ok "Created ~/.zshrc.local"
fi

# ── Executable bits (stow preserves them, but a fresh clone may not) ──────────
if [[ "$SIMULATE" == 0 ]]; then
  chmod +x "$DOTFILES_DIR"/scripts/*.sh 2>/dev/null || true
  chmod +x "$DOTFILES_DIR"/scripts/hooks/*.sh 2>/dev/null || true
  chmod +x "$DOTFILES_DIR"/personal/claude/.claude/hooks/*.py 2>/dev/null || true
  chmod +x "$DOTFILES_DIR"/personal/claude/.claude/statusline.sh 2>/dev/null || true
  chmod +x "$DOTFILES_DIR"/work/cursor/.cursor/hooks/*.py 2>/dev/null || true
fi

echo
if [[ "$SIMULATE" == 1 ]]; then
  ok "Simulation complete — nothing was changed."
else
  ok "Linked shared + $PROFILE into \$HOME."
  info "Run 'exec zsh' or open a new terminal to load the new configuration."
fi
