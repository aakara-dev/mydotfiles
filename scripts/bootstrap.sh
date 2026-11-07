#!/usr/bin/env bash
# Install Homebrew, the bundles selected in machine.env, and uv/npm CLI tools.
# Idempotent: re-run any time after editing machine.env or a Brewfile.
#
#   scripts/bootstrap.sh
#
# Each Brewfile is applied separately and a failure does not abort the run: on a
# Jamf machine a cask IT already manages can error, and that must not block the
# CLI tools. App casks also skip themselves when the .app already exists.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$DOTFILES_DIR/scripts/lib.sh"
load_machine_env

# ── Corporate TLS (before any download) ───────────────────────────────────────
if [[ "${CORP_CA_BUNDLE:-}" == "$DEFAULT_CA_BUNDLE" ]]; then
  bash "$DOTFILES_DIR/scripts/ca-bundle.sh" "$DEFAULT_CA_BUNDLE" ||
    info "CA bundle not refreshed — TLS may fail behind a corporate proxy."
fi
apply_corp_ca

# ── Xcode command line tools ──────────────────────────────────────────────────
if ! xcode-select -p >/dev/null 2>&1; then
  info "Installing Xcode Command Line Tools (a GUI dialog will appear)…"
  xcode-select --install || true
  info "Re-run this script once the installer finishes."
  exit 1
fi

# ── Homebrew ──────────────────────────────────────────────────────────────────
if ! command -v brew >/dev/null && [[ ! -x /opt/homebrew/bin/brew && ! -x /usr/local/bin/brew ]]; then
  if ! is_admin; then
    err "Homebrew is not installed and $USER is not an admin."
    err "Install Homebrew from Self Service / ask IT (or get temporary admin), then re-run."
    exit 1
  fi
  info "Installing Homebrew (asks for your password once)…"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [[ -x "$candidate" ]]; then
    eval "$("$candidate" shellenv)"
    break
  fi
done
export HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
# A standard user cannot write /Applications: install app casks per-user instead.
# One fixed app folder per machine (DOTFILES_APPDIR), the same one interactive
# `brew upgrade` uses via exports.zsh, so installs and upgrades never disagree.
appdir="${DOTFILES_APPDIR:-}"
if [[ -z "$appdir" ]] && ! is_admin; then appdir="$HOME/Applications"; fi
if [[ -n "$appdir" && -z "${HOMEBREW_CASK_OPTS:-}" ]]; then
  mkdir -p "$appdir" 2>/dev/null || true
  export HOMEBREW_CASK_OPTS="--appdir=$appdir"
  info "App casks go to ${appdir/#$HOME/$TILDE}."
fi
if [[ "$appdir" == /Applications ]] && ! is_admin; then
  info "Not an admin right now — elevate (JIT) first, or casks into /Applications will fail."
fi
[[ -n "$DOTFILES_SKIP" ]] && info "Skipping (DOTFILES_SKIP): $DOTFILES_SKIP"
ok "Homebrew at ${HOMEBREW_PREFIX:-unknown}"
brew update || info "brew update failed (network/proxy) — continuing with the local index."

# ── Bundles ───────────────────────────────────────────────────────────────────
# One bundle per file, each filtered by DOTFILES_SKIP; a failure (e.g. a package
# IT blocks) is reported and the rest still install.
failed=()
filtered="$(mktemp -t brewfile)"
trap 'rm -f "$filtered"' EXIT
while IFS= read -r file; do
  info "brew bundle: ${file#"$DOTFILES_DIR"/}"
  filter_brewfile "$file" >"$filtered"
  if ! HOMEBREW_NO_AUTO_UPDATE=1 brew bundle --file="$filtered"; then
    failed+=("${file#"$DOTFILES_DIR"/}")
  fi
done < <(selected_brewfiles)
if ((${#failed[@]})); then
  info "some packages failed (see above): ${failed[*]}"
  info "If IT blocks one, add its name to DOTFILES_SKIP in ${MACHINE_ENV/#$HOME/$TILDE} and re-run."
fi

# zsh's compinit refuses group-writable completion dirs; Homebrew's documented fix.
chmod go-w "$HOMEBREW_PREFIX/share" "$HOMEBREW_PREFIX/share/zsh" \
  "$HOMEBREW_PREFIX/share/zsh/site-functions" 2>/dev/null || true

# ── Python CLIs via uv ────────────────────────────────────────────────────────
install_uv_tools() {
  local manifest="$1" line dbt_extras=()
  [[ -f "$manifest" ]] || return 0
  info "uv tools: ${manifest#"$DOTFILES_DIR"/}"
  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(echo "$line" | xargs)"
    [[ -z "$line" ]] && continue
    is_skipped "${line%%[=<>[]*}" && continue
    # dbt adapters are libraries, not CLIs: install them as extras of dbt-core.
    case "$line" in
      dbt-core) continue ;;
      dbt-*)
        dbt_extras+=(--with "$line")
        continue
        ;;
    esac
    if uv tool install --quiet "$line" >/dev/null 2>&1; then ok "  $line"; else info "  $line — failed"; fi
  done <"$manifest"
  if ((${#dbt_extras[@]})); then
    if uv tool install --quiet "${dbt_extras[@]}" dbt-core >/dev/null 2>&1; then
      ok "  dbt-core ${dbt_extras[*]}"
    else
      info "  dbt-core — failed"
    fi
  fi
}

if command -v uv >/dev/null; then
  install_uv_tools "$DOTFILES_DIR/brew/uv-tools.txt"
  has_bundle data && install_uv_tools "$DOTFILES_DIR/brew/extra/uv-tools.txt"
fi

# ── npm CLIs (docs bundle only) ───────────────────────────────────────────────
if has_bundle docs && command -v pnpm >/dev/null; then
  info "npm tools: brew/extra/npm-tools.txt"
  export PNPM_HOME="$HOME/Library/pnpm"
  mkdir -p "$PNPM_HOME/bin"
  export PATH="$PNPM_HOME/bin:$PATH"
  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(echo "$line" | xargs)"
    [[ -z "$line" ]] && continue
    is_skipped "$line" && continue
    if pnpm add -g "$line" >/dev/null 2>&1; then ok "  $line"; else info "  $line — failed"; fi
  done <"$DOTFILES_DIR/brew/extra/npm-tools.txt"
fi

# ── pre-commit hooks for this repo ────────────────────────────────────────────
if command -v pre-commit >/dev/null; then
  if (cd "$DOTFILES_DIR" && pre-commit install >/dev/null 2>&1); then
    ok "pre-commit installed in this repo"
  else
    info "pre-commit install failed — run it manually in $DOTFILES_DIR"
  fi
fi

ok "Bootstrap complete."
