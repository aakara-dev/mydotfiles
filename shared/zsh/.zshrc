# ~/.zshrc — managed by dotfiles (github: <you>/dotfiles). Do not edit in place.
# Edit the source: $DOTFILES/shared/zsh/.zshrc, then `reload`.
#
# Load order (later layers override earlier ones):
#   path → exports → aliases → functions → modules/* → profile.d/* → ~/.zshrc.local
#
# Secrets (JIRA/Confluence tokens, etc.) are NOT stored in this repo. Export
# them in ~/.zshrc.local, which is machine-local and loaded last, never committed.

# Where the repo actually lives. link.sh writes ~/.dotfiles-path at install time,
# so the clone can sit anywhere — you are not required to clone to a fixed path.
if [[ -z "${DOTFILES:-}" ]]; then
  if [[ -r "$HOME/.dotfiles-path" ]]; then
    DOTFILES="$(<"$HOME/.dotfiles-path")"
  elif [[ -L "${(%):-%N}" ]]; then
    # Fall back to resolving this file's own symlink back into the repo.
    DOTFILES="${${:-${(%):-%N}}:A:h:h:h}"
  else
    DOTFILES="$HOME/.mydotfiles"
  fi
fi
export DOTFILES
export ZSH_CONF="$HOME/.config/zsh"

# ── Profile (personal | work) ─────────────────────────────────────────────────
# Written by `install.sh --profile`; overridable per-shell via DOTFILES_PROFILE.
if [[ -z "${DOTFILES_PROFILE:-}" && -r "$HOME/.dotfiles-profile" ]]; then
  DOTFILES_PROFILE="$(<"$HOME/.dotfiles-profile")"
fi
export DOTFILES_PROFILE="${DOTFILES_PROFILE:-personal}"

_load() { [[ -r "$1" ]] && source "$1"; }

# ── PATH first ────────────────────────────────────────────────────────────────
# Must precede oh-my-zsh: its plugins probe for binaries at load time.
_load "$ZSH_CONF/path.zsh"

# ── Oh-my-zsh ─────────────────────────────────────────────────────────────────
export ZSH="$HOME/.oh-my-zsh"

plugins=(
  git
  ssh-agent
  kubectl
  python
  pip
  fzf
  zsh-autosuggestions
  zsh-syntax-highlighting
  zsh-completions
  zsh-bat
)
# zoxide, direnv, atuin and starship are initialised below via eval — not omz plugins.
# uv has no omz plugin; its completions load in modules/python.zsh.

# oh-my-zsh.sh calls compinit itself, uncached (full security audit + rescan
# every startup) — and plugins sourced later in oh-my-zsh.sh call `compdef`
# inline, so compinit must have genuinely run by the time it does. Wrap it so
# OUR freshness check picks -C vs. a full rebuild; this becomes the only real
# compinit call for the whole shell (oh-my-zsh's internal call triggers it).
#
# The `(#q...)` glob-qualifier form below needs EXTENDED_GLOB — without it,
# zsh doesn't error, it just silently treats the whole expression as always
# non-empty, so the "stale" branch always wins and every shell does a full
# rebuild. (That's exactly what was happening here before this was added.)
setopt EXTENDED_GLOB
compinit() {
  unfunction compinit
  autoload -Uz compinit
  local dump="${ZSH_COMPDUMP:-${ZDOTDIR:-$HOME}/.zcompdump}"
  if [[ -n ${dump}(#qN.mh+24) ]]; then
    compinit -d "$dump"
  else
    compinit -C -d "$dump"
  fi
}
_load "$ZSH/oh-my-zsh.sh"

# ── Config layers ─────────────────────────────────────────────────────────────
_load "$ZSH_CONF/exports.zsh"    # non-secret env (committed)
_load "$ZSH_CONF/aliases.zsh"
_load "$ZSH_CONF/functions.zsh"

# Tool modules — auto-discovered. Drop a new file in modules/ and it loads.
# Scaffold one with: scripts/new-module.sh <tool>
for _f in "$ZSH_CONF"/modules/*.zsh(N); do source "$_f"; done

# Profile layer — personal/ or work/ only. Loaded after modules so it can override.
for _f in "$ZSH_CONF"/profile.d/*.zsh(N); do source "$_f"; done
unset _f

# ── Completions ───────────────────────────────────────────────────────────────
# compinit already ran once — via the wrapper above, triggered by oh-my-zsh's
# internal call — so only completion styling belongs here now.
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# ── fzf ───────────────────────────────────────────────────────────────────────
_load ~/.fzf.zsh
export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'

# ── Shell integrations ────────────────────────────────────────────────────────
command -v zoxide   &>/dev/null && eval "$(zoxide init zsh)"
command -v direnv   &>/dev/null && eval "$(direnv hook zsh)"
command -v atuin    &>/dev/null && eval "$(atuin init zsh --disable-up-arrow)"
command -v starship &>/dev/null && eval "$(starship init zsh)"

# ── History ───────────────────────────────────────────────────────────────────
HISTSIZE=50000
SAVEHIST=50000
HISTFILE="$HOME/.zsh_history"
setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS
setopt SHARE_HISTORY APPEND_HISTORY EXTENDED_HISTORY
setopt HIST_VERIFY

# ── Machine-local overrides (never committed) ─────────────────────────────────
# Anything genuinely unique to THIS laptop. Prefer profile.d/ for anything that
# should follow you to another machine.
_load "$HOME/.zshrc.local"
