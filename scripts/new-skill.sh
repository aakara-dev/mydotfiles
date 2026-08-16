#!/usr/bin/env bash
# Scaffold an agent skill for Claude Code, Cursor, or both.
#
#   scripts/new-skill.sh <name>              both packs
#   scripts/new-skill.sh <name> --claude     Claude Code only (personal machine)
#   scripts/new-skill.sh <name> --cursor     Cursor only (work machine)
#
# Both agents use the same SKILL.md format, so a skill written once works in
# either place. This keeps the two packs from drifting.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

NAME="${1:?Usage: $0 <skill-name> [--claude|--cursor]}"
shift || true

WANT_CLAUDE=1
WANT_CURSOR=1
for arg in "$@"; do
  case "$arg" in
    --claude) WANT_CURSOR=0 ;;
    --cursor) WANT_CLAUDE=0 ;;
  esac
done

# The invocation name comes from the DIRECTORY, not the frontmatter — so the
# directory name is what you will type as /<name>.
if [[ ! "$NAME" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "Skill name must be lowercase letters, digits and hyphens: '$NAME'" >&2
  exit 1
fi

write_skill() {
  local dest="$1"
  if [[ -e "$dest" ]]; then
    echo "  exists, skipping: ${dest#"$DOTFILES_DIR"/}"
    return
  fi
  mkdir -p "$(dirname "$dest")"
  cat >"$dest" <<EOF
---
name: $NAME
description: >-
  <One or two sentences: what this does, then "Use when ..." with the concrete
  triggers. This text is how the agent decides to load the skill, so lead with
  the use case and be specific about the words a user would actually type.>
# Optional — auto-activate on matching files instead of waiting to be invoked:
# paths: ["**/*.py", "**/*.sql"]
# Optional — grant tools without a prompt for the invoking turn:
# allowed-tools: Read, Grep, Glob, Bash(some-tool:*)
---

# $NAME

## Instructions

1. <First step. Be concrete — name the command, not the intention.>
2. <Second step.>
3. <Report what you did and what the user should check.>

## Rules

- <A constraint that prevents a specific failure you have actually hit.>
- <Another.>

## Do not

- <The mistake this skill exists to prevent.>
EOF
  echo "  created: ${dest#"$DOTFILES_DIR"/}"
}

echo "Scaffolding skill '$NAME':"
((WANT_CLAUDE)) && write_skill "$DOTFILES_DIR/personal/claude/.claude/skills/$NAME/SKILL.md"
((WANT_CURSOR)) && write_skill "$DOTFILES_DIR/work/cursor/.cursor/skills/$NAME/SKILL.md"

echo
echo "Invoke with: /$NAME   (the directory name is the command name)"
echo "Skills are picked up on the next agent session — no relink needed, the"
echo "skills/ directory is already symlinked."
