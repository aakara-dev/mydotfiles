#!/usr/bin/env bash
# Apply the MCP server manifest to this machine.
#
# User-scope MCP servers live in ~/.claude.json, which also holds OAuth session
# state and per-project trust decisions — so it cannot be symlinked into the
# repo. This script replays the version-controlled manifest onto the machine
# instead, which is idempotent and safe to re-run.
#
#   scripts/mcp-install.sh             apply enabled servers
#   scripts/mcp-install.sh --list      show manifest and current state
#   scripts/mcp-install.sh --dry-run   print the commands without running them
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$DOTFILES_DIR/personal/mcp-servers.json"

DRY_RUN=0
LIST_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --list) LIST_ONLY=1 ;;
    -h | --help)
      sed -n '2,12p' "$0" | sed 's/^# \?//'
      exit 0
      ;;
  esac
done

command -v jq >/dev/null || {
  echo "jq is required. brew install jq" >&2
  exit 1
}
[[ -r "$MANIFEST" ]] || {
  echo "Manifest not found: $MANIFEST" >&2
  exit 1
}

if ! command -v claude >/dev/null; then
  echo "claude CLI not found — install Claude Code first, then re-run." >&2
  exit 1
fi

echo "Manifest: $MANIFEST"
echo

if [[ "$LIST_ONLY" == 1 ]]; then
  jq -r '.servers | to_entries[] |
    "\(.value.enabled | if . then "enabled " else "disabled" end)  \(.key)  — \(.value.description)"' \
    "$MANIFEST"
  echo
  echo "Currently installed:"
  claude mcp list 2>/dev/null || echo "  (none)"
  exit 0
fi

installed="$(claude mcp list 2>/dev/null || true)"

while IFS= read -r name; do
  enabled="$(jq -r --arg n "$name" '.servers[$n].enabled' "$MANIFEST")"
  desc="$(jq -r --arg n "$name" '.servers[$n].description' "$MANIFEST")"

  if [[ "$enabled" != "true" ]]; then
    echo "skip     $name  (disabled in manifest)"
    continue
  fi

  # Warn about unset variables rather than installing a server that cannot work.
  missing=()
  while IFS= read -r var; do
    [[ -z "$var" ]] && continue
    [[ -z "${!var:-}" ]] && missing+=("$var")
  done < <(jq -r --arg n "$name" '.servers[$n].requires[]?' "$MANIFEST")

  if ((${#missing[@]})); then
    echo "WARN     $name  — unset: ${missing[*]}"
    echo "         run 'secrets edit shared' to add them, then re-run this script"
  fi

  if grep -q "^$name\b" <<<"$installed" 2>/dev/null; then
    echo "present  $name  — removing to re-apply manifest"
    [[ "$DRY_RUN" == 0 ]] && claude mcp remove "$name" --scope user 2>/dev/null || true
  fi

  config="$(jq -c --arg n "$name" '.servers[$n].config' "$MANIFEST")"

  echo "install  $name  — $desc"
  if [[ "$DRY_RUN" == 1 ]]; then
    echo "         claude mcp add-json --scope user $name '$config'"
  else
    claude mcp add-json --scope user "$name" "$config"
  fi
done < <(jq -r '.servers | keys[]' "$MANIFEST")

echo
echo "Done. Verify with: claude mcp list"
echo "Note: \${VAR} references resolve from the environment at server start, so the"
echo "      sops-loaded secrets must be present in the shell that launches Claude."
