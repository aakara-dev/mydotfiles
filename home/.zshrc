# ~/.zshrc — managed by dotfiles. Edit $DOTFILES/home/.zshrc, then `reload`.
#
# One config for every machine. Per-machine choices (bundles, container runtime,
# AI tool, identity) come from ~/.config/dotfiles/machine.env; modules in conf.d/
# guard themselves on the tools they need, so nothing here is profile-specific.
#
# Load order: path → env → completions/compinit → aliases → functions → conf.d/* → ~/.zshrc.local
# Secrets never live in the repo: export them in ~/.zshrc.local (loaded last).

if [[ -z "${DOTFILES:-}" ]]; then
  if [[ -r "$HOME/.dotfiles-path" ]]; then
    DOTFILES="$(<"$HOME/.dotfiles-path")"
  else
    DOTFILES="${${:-${(%):-%N}}:A:h}" && DOTFILES="${DOTFILES:h}"
  fi
fi
export DOTFILES
export ZSH_CONF="${ZSH_CONF:-$HOME/.config/zsh}"

# Machine choices (DOTFILES_RUNTIME, DOTFILES_AI, DOTFILES_IDENTITY, CORP_CA_BUNDLE).
[[ -r "$HOME/.config/dotfiles/machine.env" ]] && source "$HOME/.config/dotfiles/machine.env"

_load() { [[ -r "$1" ]] && source "$1"; }

_load "$ZSH_CONF/path.zsh"
_load "$ZSH_CONF/exports.zsh"

# ── Options ───────────────────────────────────────────────────────────────────
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT
setopt INTERACTIVE_COMMENTS NO_BEEP EXTENDED_GLOB
HISTSIZE=50000
SAVEHIST=50000
HISTFILE="$HOME/.zsh_history"
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS HIST_VERIFY
setopt SHARE_HISTORY EXTENDED_HISTORY

bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[[1;3D' backward-word   # alt-left
bindkey '^[[1;3C' forward-word    # alt-right

# ── Completions ───────────────────────────────────────────────────────────────
# Homebrew ships most completions in site-functions. The few tools that don't
# are generated ONCE into a cache and regenerated only when the binary changes,
# instead of forking `tool completion zsh` on every shell start.
_zcomp_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
[[ -d "$_zcomp_cache" ]] || mkdir -p "$_zcomp_cache"
_cache_completion() {
  local name="$1" bin
  shift
  bin="$(command -v "$name" 2>/dev/null)" || return 0
  local out="$_zcomp_cache/_$name"
  if [[ ! -s "$out" || "$bin" -nt "$out" ]]; then
    "$@" >|"$out" 2>/dev/null || rm -f "$out"
  fi
}
_cache_completion docker     docker completion zsh      # Docker Desktop and Rancher (moby) alike
_cache_completion gh         gh completion -s zsh
_cache_completion glab       glab completion -s zsh
_cache_completion azd        azd completion zsh
_cache_completion zellij     zellij setup --generate-completion zsh
_cache_completion databricks databricks completion zsh
_cache_completion jira       jira completion zsh

fpath=(
  "$_zcomp_cache"
  "$HOMEBREW_PREFIX/share/zsh/site-functions"
  "$HOMEBREW_PREFIX/share/zsh-completions"
  $fpath
)
unset _zcomp_cache

# Full compinit (with security audit) at most once a day; otherwise trust the dump.
# If it reports insecure directories, run: chmod go-w "$(brew --prefix)/share" (bootstrap does).
autoload -Uz compinit
_zdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump-$ZSH_VERSION"
if [[ -n ${_zdump}(#qN.mh+24) || ! -s "$_zdump" ]]; then
  compinit -d "$_zdump"
else
  compinit -C -d "$_zdump"
fi
unset _zdump

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"

# ── Aliases, functions, tool modules ──────────────────────────────────────────
_load "$ZSH_CONF/aliases.zsh"
_load "$ZSH_CONF/functions.zsh"
for _f in "$ZSH_CONF"/conf.d/*.zsh(N); do source "$_f"; done
unset _f

# ── Shell integrations ────────────────────────────────────────────────────────
(( $+commands[fzf] ))      && source <(fzf --zsh)
(( $+commands[zoxide] ))   && eval "$(zoxide init zsh)"
(( $+commands[direnv] ))   && eval "$(direnv hook zsh)"
(( $+commands[atuin] ))    && eval "$(atuin init zsh --disable-up-arrow)"
(( $+commands[starship] )) && eval "$(starship init zsh)"

# Plugins last: syntax highlighting must wrap every widget defined above.
_load "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
_load "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# ── Machine-local overrides and secrets (never committed) ─────────────────────
_load "$HOME/.zshrc.local"
