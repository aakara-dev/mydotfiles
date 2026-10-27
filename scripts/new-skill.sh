#!/usr/bin/env bash
# Scaffold an agent skill in agents/skills/.
#
#   scripts/new-skill.sh <name>
#
# Claude Code and Cursor read the same SKILL.md format, so there is one copy;
# `./install.sh link` exposes it to whichever agents are installed.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

NAME="${1:?Usage: $0 <skill-name>}"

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
# Optional (Claude Code; Cursor ignores it) — auto-activate on matching files:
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
write_skill "$DOTFILES_DIR/agents/skills/$NAME/SKILL.md"

echo
echo "Invoke with: /$NAME   (the directory name is the command name)"
echo "Run ./install.sh link once to expose the new skill directory, then start a"
echo "new agent session."
