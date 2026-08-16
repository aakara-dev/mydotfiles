# 10-projects.zsh — personal project shortcuts (profile: personal)

export DEV_ROOT="${DEV_ROOT:-$HOME/dev}"

alias dev="cd $DEV_ROOT"
alias play="cd $DEV_ROOT/playground"
alias personal="cd $DEV_ROOT/personal"
alias dots="cd $DOTFILES"

# ── Docker Desktop ────────────────────────────────────────────────────────────
# The personal machine runs Docker Desktop (work runs Rancher). The shared
# docker module already sources Docker.app completions when present.
[[ -d /Applications/Docker.app ]] && export DOCKER_DESKTOP=1

# ── Local models ──────────────────────────────────────────────────────────────
if command -v ollama &>/dev/null; then
  alias oll='ollama run'
  alias olls='ollama list'
  alias ollp='ollama ps'
fi
