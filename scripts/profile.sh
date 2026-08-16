#!/usr/bin/env bash
# Resolve, set, and report the active dotfiles profile.
#
#   scripts/profile.sh              print the resolved profile
#   scripts/profile.sh detect       print what auto-detection would choose
#   scripts/profile.sh set <name>   persist a profile to ~/.dotfiles-profile
#   scripts/profile.sh explain      show how the profile was resolved
#
# Resolution order, first hit wins:
#   1. $DOTFILES_PROFILE
#   2. ~/.dotfiles-profile
#   3. auto-detection (Jamf/MDM enrollment, corporate home directory)
#   4. "personal"
set -euo pipefail

PROFILE_FILE="$HOME/.dotfiles-profile"
VALID=(personal work)

is_valid() {
  local candidate="$1" p
  for p in "${VALID[@]}"; do [[ "$p" == "$candidate" ]] && return 0; done
  return 1
}

# Auto-detect: a Jamf-enrolled machine, or a home directory that carries a
# corporate domain, is the work laptop.
detect() {
  if command -v profiles >/dev/null 2>&1; then
    if profiles status -type enrollment 2>/dev/null | grep -qi 'MDM enrollment: Yes'; then
      echo work
      return
    fi
  fi

  # Corporate account names on macOS often embed the AD domain, e.g.
  # /Users/first.last@in.example.com
  if [[ "$HOME" == *@* ]]; then
    echo work
    return
  fi

  if [[ -d "/Library/Application Support/JAMF" ]]; then
    echo work
    return
  fi

  echo personal
}

resolve() {
  if [[ -n "${DOTFILES_PROFILE:-}" ]] && is_valid "$DOTFILES_PROFILE"; then
    echo "$DOTFILES_PROFILE"
    return
  fi
  if [[ -r "$PROFILE_FILE" ]]; then
    local stored
    stored="$(tr -d '[:space:]' <"$PROFILE_FILE")"
    if is_valid "$stored"; then
      echo "$stored"
      return
    fi
  fi
  detect
}

explain() {
  echo "Profile resolution"
  echo "  \$DOTFILES_PROFILE      : ${DOTFILES_PROFILE:-<unset>}"
  if [[ -r "$PROFILE_FILE" ]]; then
    echo "  ~/.dotfiles-profile    : $(tr -d '[:space:]' <"$PROFILE_FILE")"
  else
    echo "  ~/.dotfiles-profile    : <absent>"
  fi
  echo "  auto-detect would say  : $(detect)"
  echo "  ─────────────────────────────────"
  echo "  resolved               : $(resolve)"
}

case "${1:-print}" in
  print) resolve ;;
  detect) detect ;;
  explain) explain ;;
  set)
    target="${2:-}"
    if ! is_valid "$target"; then
      echo "Usage: $0 set <${VALID[*]}>" >&2
      exit 1
    fi
    printf '%s\n' "$target" >"$PROFILE_FILE"
    echo "Profile set to '$target' ($PROFILE_FILE)"
    ;;
  *)
    echo "Usage: $0 [print|detect|explain|set <profile>]" >&2
    exit 1
    ;;
esac
