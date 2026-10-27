#!/usr/bin/env bash
# Symlink the repo into $HOME: home/ always, plus the AI pack(s) from machine.env.
#
#   scripts/link.sh              link (idempotent)
#   scripts/link.sh --simulate   show what would change, touch nothing
#   scripts/link.sh --unlink     remove the links this script manages
#
# --no-folding is load-bearing: without it stow links whole directories
# (~/.claude -> repo), and the tools' runtime state would land in the repo.
# Skills and AGENTS.md are linked explicitly so both AI tools share one copy.
# ~/.ssh/config is never managed; see ssh/config.template.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$DOTFILES_DIR/scripts/lib.sh"
STAMP="$(date +%Y%m%d%H%M%S)"

SIMULATE=0
UNLINK=0
QUIET_LINKS=0
for arg in "$@"; do
  case "$arg" in
    --simulate | --dry-run) SIMULATE=1 ;;
    --unlink) UNLINK=1 ;;
    -h | --help)
      sed -n '2,11p' "$0" | sed 's/^# \?//'
      exit 0
      ;;
    *)
      err "Unknown argument: $arg"
      exit 1
      ;;
  esac
done

command -v stow >/dev/null || {
  err "stow not found — run: ./install.sh bootstrap"
  exit 1
}
load_machine_env "$SIMULATE"

run() {
  if [[ "$SIMULATE" == 1 ]]; then info "  would: $*"; else "$@"; fi
}
pretty() { echo "${1/#$HOME/$TILDE}"; }

# stow packages as (dir package) pairs
PKGS=("$DOTFILES_DIR home")
uses_ai claude && PKGS+=("$DOTFILES_DIR/agents claude")
uses_ai cursor && PKGS+=("$DOTFILES_DIR/agents cursor")

# A real file in the way is backed up; a link into another clone or an old layout is replaced.
clear_conflicts() {
  local dir="$1" pkg="$2" src rel dest resolved
  while IFS= read -r src; do
    rel="${src#"$dir/$pkg/"}"
    dest="$HOME/$rel"
    [[ -e "$dest" || -L "$dest" ]] || continue
    if [[ -L "$dest" ]]; then
      resolved="$(cd "$(dirname "$dest")" && realpath "$(readlink "$dest")" 2>/dev/null || true)"
      [[ "$resolved" == "$src" ]] && continue
      run rm -f "$dest"
      [[ "$SIMULATE" == 1 ]] || info "  replaced link $(pretty "$dest") (was -> ${resolved:-<broken>})"
    else
      run mv "$dest" "$dest.bak.$STAMP"
      [[ "$SIMULATE" == 1 ]] || info "  backed up $(pretty "$dest") -> $(basename "$dest").bak.$STAMP"
    fi
  done < <(find "$dir/$pkg" \( -type f -o -type l \) -not -name '.DS_Store')
}

clear_conflicts_report() {
  local dir="$1" pkg="$2" src dest replaced=0 backed=0
  while IFS= read -r src; do
    dest="$HOME/${src#"$dir/$pkg/"}"
    if [[ -L "$dest" ]]; then
      [[ "$(realpath "$dest" 2>/dev/null)" == "$src" ]] || replaced=$((replaced + 1))
    elif [[ -e "$dest" ]]; then
      backed=$((backed + 1))
      info "  would back up real file $(pretty "$dest")"
    fi
  done < <(find "$dir/$pkg" \( -type f -o -type l \) -not -name '.DS_Store')
  ((replaced == 0)) || info "  would replace $replaced link(s) that point at another clone or the old layout"
  return 0
}

stow_pkg() {
  local dir="$1" pkg="$2"
  local flags=(--no-folding --dir="$dir" --target="$HOME" --ignore='\.DS_Store')
  if [[ "$UNLINK" == 1 ]]; then flags+=(--delete); else flags+=(--restow); fi
  [[ "$SIMULATE" == 1 ]] && flags+=(--simulate)
  stow "${flags[@]}" "$pkg"
}

# Point $2 at $1. A real directory made only of links/empty dirs (old --no-folding
# layout) is removed; anything holding real files is backed up first.
link_path() {
  local src="$1" dest="$2"
  if [[ -L "$dest" ]]; then
    [[ "$(readlink "$dest")" == "$src" ]] && return 0
  elif [[ -d "$dest" ]]; then
    if [[ -z "$(find "$dest" -type f -print -quit)" ]]; then
      run rm -rf "$dest"
    else
      run mv "$dest" "$dest.bak.$STAMP"
      info "  backed up $(pretty "$dest") (held real files)"
    fi
  elif [[ -e "$dest" ]]; then
    run mv "$dest" "$dest.bak.$STAMP"
  fi
  run mkdir -p "$(dirname "$dest")"
  run ln -sfn "$src" "$dest"
  [[ "$QUIET_LINKS" == 1 ]] || ok "  $(pretty "$dest") -> ${src#"$DOTFILES_DIR"/}"
}

# One link per skill: the skills dir itself stays a real directory because the
# tools write their own runtime entries there (Claude Code: skills/synced/).
link_skills() {
  local target="$1" d name
  run mkdir -p "$target"
  # Old layout: <target>/<skill>/SKILL.md was a per-file link into personal/ or work/.
  for d in "$target"/*/; do
    [[ -d "$d" && ! -L "${d%/}" ]] || continue
    [[ -z "$(find "$d" -type f -print -quit)" ]] || continue
    if find "$d" -type l -lname '*/personal/claude/.claude/skills/*' -o -type l -lname '*/work/cursor/.cursor/skills/*' | grep -q .; then
      run rm -rf "${d%/}"
    fi
  done
  for d in "$DOTFILES_DIR"/agents/skills/*/; do
    name="$(basename "$d")"
    link_path "${d%/}" "$target/$name"
  done
}

# Links from the previous shared/personal/work layout that have no new counterpart.
prune_legacy() {
  local d
  for d in "$HOME/.config/zsh/modules" "$HOME/.config/zsh/profile.d" "$HOME/.cursor/templates"; do
    if [[ -d "$d" && -z "$(find "$d" -type f -print -quit)" ]]; then
      run rm -rf "$d"
    fi
  done
  [[ -L "$HOME/.cursor/identity.json" ]] && run rm -f "$HOME/.cursor/identity.json"
  # Broken links anywhere we manage (e.g. a rule or hook that was deleted).
  local managed=()
  for d in "$HOME/.config/zsh" "$HOME/.claude/hooks" "$HOME/.claude/agents" "$HOME/.claude/skills" \
    "$HOME/.cursor/hooks" "$HOME/.cursor/rules" "$HOME/.cursor/skills"; do
    [[ -d "$d" && ! -L "$d" ]] && managed+=("$d")
  done
  ((${#managed[@]})) || return 0
  find "${managed[@]}" -maxdepth 3 -type l ! -exec test -e {} \; -print 2>/dev/null |
    while IFS= read -r l; do
      run rm -f "$l"
    done
  return 0
}

if [[ "$UNLINK" == 1 ]]; then
  info "Unlinking…"
  for p in "${PKGS[@]}"; do read -r dir pkg <<<"$p" && stow_pkg "$dir" "$pkg" || true; done
  for l in "$HOME/.claude/CLAUDE.md" "$HOME/.gitconfig-profile" "$HOME"/.claude/skills/* "$HOME"/.cursor/skills/*; do
    if [[ -L "$l" && "$(readlink "$l")" == "$DOTFILES_DIR"/* ]]; then run rm -f "$l"; fi
  done
  run rm -f "$HOME/.cursor/rules/00-core.mdc"
  ok "Unlinked. Backups matching *.bak.* were left in place."
  exit 0
fi

info "Migrating links from older layouts…"
prune_legacy

for p in "${PKGS[@]}"; do
  read -r dir pkg <<<"$p"
  info "Stowing $pkg/…"
  if [[ "$SIMULATE" == 1 ]]; then
    n="$(find "$dir/$pkg" \( -type f -o -type l \) -not -name '.DS_Store' | wc -l | xargs)"
    clear_conflicts_report "$dir" "$pkg"
    info "  would link $n file(s) from $pkg/"
  else
    clear_conflicts "$dir" "$pkg"
    stow_pkg "$dir" "$pkg"
  fi
done

info "Agent instructions and skills…"
if uses_ai claude; then
  link_path "$DOTFILES_DIR/agents/AGENTS.md" "$HOME/.claude/CLAUDE.md"
  link_skills "$HOME/.claude/skills"
fi
if uses_ai cursor; then
  link_skills "$HOME/.cursor/skills"
  run bash "$DOTFILES_DIR/scripts/gen-cursor-rules.sh"
  ok "  ~/.cursor/rules/00-core.mdc generated from agents/AGENTS.md"
  if [[ ! -f "$HOME/.cursor/cli-config.json" ]]; then
    # Copied, not linked: Cursor rewrites this file.
    run cp "$DOTFILES_DIR/agents/cursor/cli-config.json.example" "$HOME/.cursor/cli-config.json"
  fi
fi

info "Git identity and repo path…"
link_path "$HOME/.gitconfig-$DOTFILES_IDENTITY" "$HOME/.gitconfig-profile"
if [[ "$SIMULATE" == 0 ]]; then
  printf '%s\n' "$DOTFILES_DIR" >"$HOME/.dotfiles-path"
  chmod +x "$DOTFILES_DIR"/scripts/*.sh "$DOTFILES_DIR"/agents/*/.*/hooks/*.py \
    "$DOTFILES_DIR/agents/claude/.claude/statusline.sh" 2>/dev/null || true
fi

if [[ "$SIMULATE" == 1 ]]; then
  ok "Simulation complete — nothing was changed."
else
  ok "Linked. Open a new terminal or run: exec zsh"
fi
