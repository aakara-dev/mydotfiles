# github.zsh — GitHub CLI (personal work lives on GitHub; work lives on GitLab)

command -v gh &>/dev/null || return 0

eval "$(gh completion -s zsh)" 2>/dev/null || true

# ── Pull requests ─────────────────────────────────────────────────────────────
alias ghpr='gh pr create --fill'
alias ghprd='gh pr create --draft --fill'
alias ghprl='gh pr list'
alias ghprv='gh pr view --web'
alias ghprc='gh pr checks'
alias ghprm='gh pr merge --squash --delete-branch'

# ── Issues / repo ─────────────────────────────────────────────────────────────
alias ghi='gh issue list'
alias ghic='gh issue create'
alias ghrv='gh repo view --web'
alias ghrun='gh run list --limit 10'
alias ghwatch='gh run watch'

# Review the diff of a PR in delta, without leaving the terminal.
ghdiff() { gh pr diff "${1:-}" | delta; }
