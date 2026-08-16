# jira.zsh — Jira + Confluence from the terminal (ankitpokhrel/jira-cli)
#
# Credentials come from the sops-encrypted env, never from this file:
#   JIRA_API_TOKEN, JIRA_BASE_URL, JIRA_USER_EMAIL, CONFLUENCE_API_TOKEN,
#   CONFLUENCE_BASE_URL
# Configure once per machine with: jira init

command -v jira &>/dev/null || return 0

eval "$(jira completion zsh)" 2>/dev/null || true

# jira-cli reads JIRA_API_TOKEN; map from the name used by the MCP server too.
[[ -z "${JIRA_API_TOKEN:-}" && -n "${JIRA_MCP_TOKEN:-}" ]] && export JIRA_API_TOKEN="$JIRA_MCP_TOKEN"

# ── Issues ────────────────────────────────────────────────────────────────────
alias jmine='jira issue list -a$(jira me) -s~Done --plain'
alias jopen='jira issue list -s"In Progress" -a$(jira me)'
alias jsprint='jira sprint list --current --plain'
alias jboard='jira sprint list --current -a$(jira me)'
alias jview='jira issue view'
alias jcreate='jira issue create'
alias jassign='jira issue assign'

# Move an issue through the workflow: jmove PROJ-123 "In Progress"
jmove() { jira issue move "${1:?issue key}" "${2:?target status}"; }

# Open the issue for the current branch, inferring the key from the branch name
# (feature/PROJ-123-thing → PROJ-123).
jbranch() {
  local key
  key="$(git rev-parse --abbrev-ref HEAD 2>/dev/null | grep -oE '[A-Z][A-Z0-9]+-[0-9]+' | head -1)"
  [[ -z "$key" ]] && { print -u2 "No Jira key in branch name."; return 1; }
  jira issue view "$key"
}

# Start work: transition to In Progress and cut a branch named after the issue.
jstart() {
  local key="${1:?Usage: jstart PROJ-123}"
  local slug
  slug="$(jira issue view "$key" --plain 2>/dev/null | head -1 \
    | tr '[:upper:] ' '[:lower:]-' | tr -cd 'a-z0-9-' | cut -c1-40)"
  jira issue move "$key" "In Progress" \
    && git checkout -b "feature/${key}-${slug}"
}
