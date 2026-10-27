# ~/.zshrc — managed by dotfiles (github: <you>/dotfiles). Do not edit in place.
# Edit the source: $DOTFILES/home/zsh/.zshrc, then `reload`.
#
# Load order (later layers override earlier ones):
#   path → options → compinit → exports → aliases → functions → modules/*
#   → fzf/zoxide/direnv/atuin/starship → plugins → ~/.zshrc.local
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

_load() { [[ -r "$1" ]] && source "$1"; }

# ── PATH first ────────────────────────────────────────────────────────────────
_load "$ZSH_CONF/path.zsh"

# ── Options and keys (what oh-my-zsh used to set) ─────────────────────────────
setopt EXTENDED_GLOB INTERACTIVE_COMMENTS NO_BEEP
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT
WORDCHARS=''
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search     # up: prefix history search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[[1;3D' backward-word                # alt-left
bindkey '^[[1;3C' forward-word                 # alt-right

# ── Cached generators ─────────────────────────────────────────────────────────
# `tool completion zsh` and `tool init zsh` fork a process on every shell start.
# Run each once, cache the output, and regenerate only when the tool's binary is
# newer than the cache (i.e. after an upgrade). Modules use this too.
#   _cached_source <binary> <command...>
_zcache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
[[ -d "$_zcache" ]] || mkdir -p "$_zcache"
_cached_source() {
  local bin="${commands[$1]:-}" out
  [[ -n "$bin" ]] || return 0
  shift
  out="$_zcache/${${(j:_:)@}//[^A-Za-z0-9_.-]/_}.zsh"
  if [[ ! -s "$out" || "$bin" -nt "$out" ]]; then
    "$@" >|"$out" 2>/dev/null || { rm -f "$out"; return 0; }
  fi
  source "$out"
}

# ── Completions ───────────────────────────────────────────────────────────────
# Homebrew ships most completions in site-functions. Full compinit (security
# audit + rescan) at most once a day; otherwise trust the dump. -i never prompts:
# if the audit finds insecure dirs it skips them — run
# `chmod go-w "$(brew --prefix)/share"` (bootstrap does) and `doctor` checks it.
fpath=(
  "$HOMEBREW_PREFIX/share/zsh/site-functions"
  "$HOMEBREW_PREFIX/share/zsh-completions"
  $fpath
)
autoload -Uz compinit
_zdump="$_zcache/zcompdump-$ZSH_VERSION"
if [[ -s "$_zdump" && -z ${_zdump}(#qN.mh+24) ]]; then
  compinit -C -d "$_zdump"
else
  compinit -i -d "$_zdump"
fi
unset _zdump
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$_zcache/zcompcache"

# ── Config layers ─────────────────────────────────────────────────────────────
_load "$ZSH_CONF/exports.zsh"    # non-secret env (committed)
_load "$ZSH_CONF/aliases.zsh"
_load "$ZSH_CONF/functions.zsh"

# Tool modules — auto-discovered. Drop a new file in modules/ and it loads.
# Scaffold one with: scripts/new-module.sh <tool>
for _f in "$ZSH_CONF"/modules/*.zsh(N); do source "$_f"; done
unset _f

# ── fzf ───────────────────────────────────────────────────────────────────────
export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'

# ── Shell integrations (cached; see _cached_source) ───────────────────────────
_cached_source fzf fzf --zsh
_cached_source zoxide zoxide init zsh
_cached_source direnv direnv hook zsh
_cached_source atuin atuin init zsh --disable-up-arrow
_cached_source starship starship init zsh --print-full-init

# ── History ───────────────────────────────────────────────────────────────────
HISTSIZE=50000
SAVEHIST=50000
HISTFILE="$HOME/.zsh_history"
setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS
setopt SHARE_HISTORY APPEND_HISTORY EXTENDED_HISTORY
setopt HIST_VERIFY

# ── Plugins last: syntax highlighting must wrap every widget defined above ──────
_load "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
_load "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# ── Machine-local overrides (never committed) ─────────────────────────────────
# Anything unique to THIS laptop: credentials, machine-specific aliases, PATH.
# Starting points live in $DOTFILES/examples/.
_load "$HOME/.zshrc.local"
