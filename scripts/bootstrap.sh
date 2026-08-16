#!/usr/bin/env bash
# Install Homebrew, Oh-my-zsh, packages, uv tools, and npm tools.
#
#   scripts/bootstrap.sh                    full bootstrap for the resolved profile
#   scripts/bootstrap.sh --profile work     bootstrap a specific profile
#   scripts/bootstrap.sh --skip-casks       formulae only (faster; useful on Jamf machines)
#
# Package layering: shared/Brewfile → <profile>/Brewfile → Brewfile.local
# `brew bundle` is allowed to fail without aborting, because a Jamf-managed cask
# that IT already installed will report an error we do not care about.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PROFILE=""
SKIP_CASKS=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      PROFILE="${2:-}"
      shift
      ;;
    --profile=*) PROFILE="${1#*=}" ;;
    --skip-casks) SKIP_CASKS=1 ;;
    -h | --help)
      sed -n '2,10p' "$0" | sed 's/^# \?//'
      exit 0
      ;;
  esac
  shift
done
[[ -z "$PROFILE" ]] && PROFILE="$(bash "$DOTFILES_DIR/scripts/profile.sh" print)"

YELLOW=$'\033[1;33m'
GREEN=$'\033[0;32m'
NC=$'\033[0m'
info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }

info "Bootstrapping profile: $PROFILE"

# ── Xcode command line tools ──────────────────────────────────────────────────
if ! xcode-select -p >/dev/null 2>&1; then
  info "Installing Xcode Command Line Tools (a GUI dialog will appear)…"
  xcode-select --install || true
  info "Re-run this script once the installer finishes."
  exit 1
fi

# ── Homebrew ──────────────────────────────────────────────────────────────────
if ! command -v brew >/dev/null; then
  info "Installing Homebrew…"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
# Apple Silicon vs Intel — never hardcode the prefix.
for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  [[ -x "$candidate" ]] && eval "$("$candidate" shellenv)" && break
done
ok "Homebrew at ${HOMEBREW_PREFIX:-unknown}"
brew update || info "brew update failed (network/proxy) — continuing with the local index."

# ── Oh-my-zsh ─────────────────────────────────────────────────────────────────
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  info "Installing Oh-my-zsh…"
  RUNZSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
else
  ok "Oh-my-zsh present"
fi

ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
clone_if_missing() {
  [[ -d "$2" ]] || git clone --depth=1 "$1" "$2"
}
clone_if_missing https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
clone_if_missing https://github.com/zsh-users/zsh-syntax-highlighting "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
clone_if_missing https://github.com/zsh-users/zsh-completions "$ZSH_CUSTOM/plugins/zsh-completions"
clone_if_missing https://github.com/fdellwing/zsh-bat "$ZSH_CUSTOM/plugins/zsh-bat"
ok "Oh-my-zsh plugins"

# ── Homebrew packages, layered ────────────────────────────────────────────────
bundle() {
  local file="$1"
  [[ -f "$file" ]] || {
    info "No $(basename "$file") — skipping"
    return 0
  }
  info "brew bundle: ${file#"$DOTFILES_DIR"/}"
  local args=(--file="$file")
  [[ "$SKIP_CASKS" == 1 ]] && args+=(--no-upgrade)
  # A Jamf-owned cask reports an error we do not care about; do not abort.
  brew bundle "${args[@]}" || info "  some packages failed — see above (continuing)"
}

bundle "$DOTFILES_DIR/shared/Brewfile"
bundle "$DOTFILES_DIR/$PROFILE/Brewfile"
bundle "$DOTFILES_DIR/Brewfile.local"

# ── uv ────────────────────────────────────────────────────────────────────────
if ! command -v uv >/dev/null; then
  info "Installing uv…"
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi
ok "uv $(uv --version 2>/dev/null || echo '')"

# ── Python CLIs from the manifest ─────────────────────────────────────────────
if [[ -f "$DOTFILES_DIR/shared/uv-tools.txt" ]] && command -v uv >/dev/null; then
  info "Installing Python CLIs from shared/uv-tools.txt…"
  # dbt adapters and mkdocs plugins are libraries, not standalone CLIs — `uv tool
  # install` refuses them ("No executables are provided"). They must be installed
  # as --with extras of the tool whose entrypoint they extend.
  dbt_extras=()
  mkdocs_extras=()
  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(echo "$line" | xargs)"
    [[ -z "$line" ]] && continue
    case "$line" in
      dbt-core) continue ;;
      dbt-*)
        dbt_extras+=(--with "$line")
        continue
        ;;
      mkdocs) continue ;;
      mkdocs-material | mkdocstrings*)
        mkdocs_extras+=(--with "$line")
        continue
        ;;
    esac
    uv tool install --quiet "$line" 2>/dev/null && ok "  $line" || info "  $line — failed"
  done <"$DOTFILES_DIR/shared/uv-tools.txt"

  if ((${#dbt_extras[@]})); then
    uv tool install --quiet "${dbt_extras[@]}" dbt-core 2>/dev/null &&
      ok "  dbt-core ${dbt_extras[*]}" || info "  dbt-core — failed"
  fi
  if ((${#mkdocs_extras[@]})); then
    uv tool install --quiet "${mkdocs_extras[@]}" mkdocs 2>/dev/null &&
      ok "  mkdocs ${mkdocs_extras[*]}" || info "  mkdocs — failed"
  fi
fi

# ── Global npm CLIs ───────────────────────────────────────────────────────────
if [[ -f "$DOTFILES_DIR/shared/npm-tools.txt" ]] && command -v pnpm >/dev/null; then
  info "Installing npm CLIs from shared/npm-tools.txt…"
  export PNPM_HOME="$HOME/Library/pnpm"
  mkdir -p "$PNPM_HOME/bin"
  export PATH="$PNPM_HOME/bin:$PATH"
  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(echo "$line" | xargs)"
    [[ -z "$line" ]] && continue
    pnpm add -g "$line" >/dev/null 2>&1 && ok "  $line" || info "  $line — failed"
  done <"$DOTFILES_DIR/shared/npm-tools.txt"
fi

# ── kubectl plugins ───────────────────────────────────────────────────────────
if command -v kubectl-krew >/dev/null || [[ -x "$HOME/.krew/bin/kubectl-krew" ]]; then
  export PATH="$HOME/.krew/bin:$PATH"
  for plugin in ns ctx neat tree; do
    kubectl krew install "$plugin" >/dev/null 2>&1 && ok "  krew: $plugin" || true
  done
fi

# ── pre-commit hooks for this repo ────────────────────────────────────────────
if command -v pre-commit >/dev/null; then
  (cd "$DOTFILES_DIR" && pre-commit install) >/dev/null 2>&1 &&
    ok "pre-commit installed in this repo" ||
    info "pre-commit install failed — run it manually in $DOTFILES_DIR"
fi

# ── Claude Code (personal profile only) ───────────────────────────────────────
if [[ "$PROFILE" == "personal" ]] && ! command -v claude >/dev/null; then
  info "Installing Claude Code…"
  curl -fsSL https://claude.ai/install.sh | bash || info "  failed — install manually"
fi

echo
ok "Bootstrap complete for profile '$PROFILE'."
info "Next: ./install.sh link  (then: scripts/secrets.sh init)"
