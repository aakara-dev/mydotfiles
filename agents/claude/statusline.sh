#!/usr/bin/env bash
# Claude Code status line.
# Receives session JSON on stdin; prints one line.
#
# Shows: model · cwd · git branch+dirty · k8s context/ns · azure sub · venv
set -uo pipefail

input="$(cat)"

jqr() { printf '%s' "$input" | jq -r "$1" 2>/dev/null; }

DIM=$'\033[2m'; RESET=$'\033[0m'
BLUE=$'\033[34m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'
MAGENTA=$'\033[35m'; CYAN=$'\033[36m'; RED=$'\033[31m'

model="$(jqr '.model.display_name // .model.id // empty')"
cwd="$(jqr '.workspace.current_dir // .cwd // empty')"
[[ -z "$cwd" ]] && cwd="$PWD"

parts=()

[[ -n "$model" ]] && parts+=("${MAGENTA}${model}${RESET}")

# ── directory (basename, or ~ for home) ───────────────────────────────────────
short="${cwd/#$HOME/\~}"
parts+=("${BLUE}${short##*/}${RESET}")

# ── git ───────────────────────────────────────────────────────────────────────
if branch="$(git -C "$cwd" rev-parse --abbrev-ref HEAD 2>/dev/null)"; then
  dirty=""
  git -C "$cwd" diff --quiet --ignore-submodules HEAD 2>/dev/null || dirty="*"
  colour="$GREEN"
  [[ -n "$dirty" ]] && colour="$YELLOW"
  parts+=("${colour}${branch}${dirty}${RESET}")
fi

# ── kubernetes context (read from kubeconfig directly — no kubectl spawn) ─────
kubeconfig="${KUBECONFIG:-$HOME/.kube/config}"
if [[ -r "${kubeconfig%%:*}" ]] && command -v yq &>/dev/null; then
  kctx="$(yq -r '."current-context" // ""' "${kubeconfig%%:*}" 2>/dev/null)"
  if [[ -n "$kctx" && "$kctx" != "null" ]]; then
    kns="$(yq -r ".contexts[] | select(.name == \"$kctx\") | .context.namespace // \"default\"" \
      "${kubeconfig%%:*}" 2>/dev/null | head -1)"
    parts+=("${CYAN}⎈ ${kctx}/${kns:-default}${RESET}")
  fi
fi

# ── active virtualenv ─────────────────────────────────────────────────────────
if [[ -n "${VIRTUAL_ENV:-}" ]]; then
  parts+=("${GREEN}🐍 ${VIRTUAL_ENV##*/}${RESET}")
fi

# ── profile, only when it is the work machine ─────────────────────────────────
if [[ "${DOTFILES_PROFILE:-}" == "work" ]]; then
  parts+=("${RED}work${RESET}")
fi

sep=" ${DIM}·${RESET} "
out=""
for p in "${parts[@]}"; do
  [[ -n "$out" ]] && out+="$sep"
  out+="$p"
done
printf '%s%s\n' "$out" "$RESET"
