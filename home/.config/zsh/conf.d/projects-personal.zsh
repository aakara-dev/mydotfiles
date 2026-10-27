# projects-personal.zsh — personal project shortcuts. Inert unless $DEV_ROOT exists.

export DEV_ROOT="${DEV_ROOT:-$HOME/dev}"
[[ -d "$DEV_ROOT" ]] || return 0

alias dev="cd $DEV_ROOT"
alias play="cd $DEV_ROOT/playground"
alias personal="cd $DEV_ROOT/personal"
alias dots="cd $DOTFILES"

# ── Local models ──────────────────────────────────────────────────────────────
if command -v ollama &>/dev/null; then
  alias oll='ollama run'
  alias olls='ollama list'
  alias ollp='ollama ps'
fi
