#!/usr/bin/env bash
# -*- coding: utf-8 -*-
# =============================================================================
# @File           :   lib.sh
# @Date           :   Oct 27, 2026 10:50:35
# @Author         :   Aakara
# @MailTo         :   aakara.dev@gmail.com
# @Project        :   mydotfiles
# =============================================================================

# Shared helpers for install.sh and scripts/*. Source it; do not execute it.
#
# Machine choices live in ~/.config/dotfiles/machine.env (never committed):
#   DOTFILES_BUNDLES   space-separated brew/*.Brewfile names (+ extra/ opt-ins)
#   DOTFILES_RUNTIME   docker | rancher
#   DOTFILES_AI        claude | cursor | both
#   DOTFILES_IDENTITY  personal | work   (default git identity outside includeIf dirs)
#   CORP_CA_BUNDLE     optional path to a corporate root CA bundle
#   DOTFILES_SKIP      packages this machine must not install (IT policy)
#   DOTFILES_APPDIR    where app casks are installed and upgraded

# shellcheck disable=SC2034  # colours/vars are used by the scripts that source this
DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
MACHINE_ENV="${MACHINE_ENV:-$HOME/.config/dotfiles/machine.env}"

YELLOW=$'\033[1;33m'
GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
BOLD=$'\033[1m'
NC=$'\033[0m'
TILDE='~' # replacement text for ${var/#$HOME/$TILDE}; a literal ~ would expand
info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }
err() { printf '%s[err]%s   %s\n' "$RED" "$NC" "$*" >&2; }

# A Jamf-enrolled Mac, or a home directory carrying an AD domain, is a work machine.
is_managed_mac() {
  [[ -d "/Library/Application Support/JAMF" ]] && return 0
  [[ "$HOME" == *@* ]] && return 0
  command -v profiles >/dev/null 2>&1 &&
    profiles status -type enrollment 2>/dev/null | grep -qi 'MDM enrollment: Yes'
}

# Print a machine.env with defaults chosen from auto-detection.
default_machine_env() {
  if is_managed_mac; then
    cat <<'EOF'
DOTFILES_BUNDLES="core tui azure k8s iac data"
DOTFILES_RUNTIME=rancher
DOTFILES_AI=cursor
DOTFILES_IDENTITY=work
# Where app casks go, for install AND upgrade (exports.zsh sets HOMEBREW_CASK_OPTS
# from it). ~/Applications needs no admin to install or upgrade.
DOTFILES_APPDIR="$HOME/Applications"
# Packages IT does not permit on this machine, by Homebrew/uv name, space-separated.
# Skipped by bootstrap, --check, doctor and cleanup. e.g. DOTFILES_SKIP="ghostty raycast"
DOTFILES_SKIP=""
# Built from the macOS keychains by bootstrap (scripts/ca-bundle.sh), so tools with
# their own CA store trust the MDM-installed proxy root. Set empty to disable.
CORP_CA_BUNDLE="$HOME/.config/dotfiles/ca-bundle.pem"
EOF
  else
    cat <<'EOF'
DOTFILES_BUNDLES="core tui azure k8s iac data"
DOTFILES_RUNTIME=docker
DOTFILES_AI=claude
DOTFILES_IDENTITY=personal
# Where app casks go, for install AND upgrade (exports.zsh sets HOMEBREW_CASK_OPTS).
DOTFILES_APPDIR=/Applications
CORP_CA_BUNDLE=
# Packages IT does not permit on this machine, by Homebrew/uv name, space-separated.
# Skipped by bootstrap, --check, doctor and cleanup. e.g. DOTFILES_SKIP="ghostty raycast"
DOTFILES_SKIP=""
EOF
  fi
}

# Admin rights decide whether Homebrew can be installed and casks can write to
# /Applications. Jamf machines often run as a standard user.
is_admin() { id -Gn 2>/dev/null | tr ' ' '\n' | grep -qx admin; }

# The bundle bootstrap generates when CORP_CA_BUNDLE points here.
DEFAULT_CA_BUNDLE="$HOME/.config/dotfiles/ca-bundle.pem"

# Export the corporate CA for the installer's own brew/uv/curl/pnpm calls;
# exports.zsh does the same for interactive shells.
apply_corp_ca() {
  [[ -n "${CORP_CA_BUNDLE:-}" && -r "$CORP_CA_BUNDLE" ]] || return 0
  export SSL_CERT_FILE="$CORP_CA_BUNDLE" REQUESTS_CA_BUNDLE="$CORP_CA_BUNDLE" \
    CURL_CA_BUNDLE="$CORP_CA_BUNDLE" NODE_EXTRA_CA_CERTS="$CORP_CA_BUNDLE" \
    GIT_SSL_CAINFO="$CORP_CA_BUNDLE" UV_NATIVE_TLS=1
}

# True if an app bundle exists in either Applications folder.
app_installed() { [[ -d "/Applications/$1.app" || -d "$HOME/Applications/$1.app" ]]; }

# Create machine.env on first run (unless simulating), then load it.
load_machine_env() {
  local simulate="${1:-0}"
  if [[ ! -r "$MACHINE_ENV" ]]; then
    if [[ "$simulate" == 1 ]]; then
      if [[ -z "${DOTFILES_ENV_SHOWN:-}" ]]; then
        info "would create ${MACHINE_ENV/#$HOME/$TILDE} with detected defaults:"
        default_machine_env | sed 's/^/          /'
        export DOTFILES_ENV_SHOWN=1
      fi
      # shellcheck disable=SC1090
      source <(default_machine_env)
      return
    fi
    mkdir -p "$(dirname "$MACHINE_ENV")"
    default_machine_env >"$MACHINE_ENV"
    ok "created ${MACHINE_ENV/#$HOME/$TILDE} — edit it to change bundles, runtime or AI tool"
  fi
  # shellcheck disable=SC1090
  source "$MACHINE_ENV"
  DOTFILES_BUNDLES="${DOTFILES_BUNDLES:-core}"
  DOTFILES_RUNTIME="${DOTFILES_RUNTIME:-docker}"
  DOTFILES_AI="${DOTFILES_AI:-claude}"
  DOTFILES_IDENTITY="${DOTFILES_IDENTITY:-personal}"
  DOTFILES_SKIP="${DOTFILES_SKIP:-}"
  DOTFILES_APPDIR="${DOTFILES_APPDIR:-}"
  export DOTFILES_BUNDLES DOTFILES_RUNTIME DOTFILES_AI DOTFILES_IDENTITY CORP_CA_BUNDLE DOTFILES_SKIP DOTFILES_APPDIR
}

uses_ai() { [[ "$DOTFILES_AI" == "$1" || "$DOTFILES_AI" == both ]]; }
has_bundle() { [[ " $DOTFILES_BUNDLES " == *" $1 "* ]]; }

# Every Brewfile this machine selects, in install order, plus Brewfile.local.
selected_brewfiles() {
  local b f
  for b in $DOTFILES_BUNDLES; do
    for f in "$DOTFILES_DIR/brew/$b.Brewfile" "$DOTFILES_DIR/brew/extra/$b.Brewfile"; do
      [[ -f "$f" ]] && echo "$f"
    done
  done
  # Runtime/AI Brewfiles are optional: on Jamf machines IT installs Rancher
  # Desktop and Cursor, so those bundles may not exist at all.
  local extras=("$DOTFILES_DIR/brew/runtime-$DOTFILES_RUNTIME.Brewfile")
  uses_ai claude && extras+=("$DOTFILES_DIR/brew/ai-claude.Brewfile")
  uses_ai cursor && extras+=("$DOTFILES_DIR/brew/ai-cursor.Brewfile")
  extras+=("$DOTFILES_DIR/Brewfile.local")
  for f in "${extras[@]}"; do
    [[ -f "$f" ]] && echo "$f"
  done
  return 0
}

# True if this machine must not install package $1 (name without tap prefix).
is_skipped() { [[ " ${DOTFILES_SKIP:-} " == *" $1 "* ]]; }

# Print a Brewfile without the brew/cask lines named in DOTFILES_SKIP.
filter_brewfile() {
  local line name
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*(brew|cask)[[:space:]]+\"([^\"]+)\" ]]; then
      name="${BASH_REMATCH[2]##*/}"
      if is_skipped "$name"; then
        echo "# skipped by DOTFILES_SKIP: $line"
        continue
      fi
    fi
    printf '%s\n' "$line"
  done <"$1"
}

# Concatenate the selected Brewfiles, minus DOTFILES_SKIP, into one temp file.
combined_brewfile() {
  local out f
  out="$(mktemp -t brewfile)"
  while IFS= read -r f; do
    [[ -f "$f" ]] && filter_brewfile "$f" >>"$out"
  done < <(selected_brewfiles)
  echo "$out"
}
