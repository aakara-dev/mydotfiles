# path.zsh — PATH construction. Order matters (first match wins).
# Arch-portable: never hardcode /opt/homebrew. Everything downstream uses
# $HOMEBREW_PREFIX, which brew shellenv exports for us.

# ── Homebrew (Apple Silicon → Intel → Linuxbrew) ──────────────────────────────
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  if [[ -x "$_brew" ]]; then
    eval "$("$_brew" shellenv)"
    break
  fi
done
unset _brew
export HOMEBREW_PREFIX="${HOMEBREW_PREFIX:-/opt/homebrew}"
export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_ENV_HINTS=1

export PNPM_HOME="$HOME/Library/pnpm"              # only used by the docs bundle

typeset -gU path  # deduplicate, preserving first occurrence
# -g is required: this file is sourced from inside _load() in .zshrc, so a bare
# `typeset -U path` would make path/PATH LOCAL to that call and the PATH built
# below would vanish when _load() returns.

path=(
  "$HOME/.local/bin"                              # uv tools, claude
  "$PNPM_HOME/bin"
  "$HOMEBREW_PREFIX/bin"
  "$HOMEBREW_PREFIX/sbin"
  "$HOMEBREW_PREFIX/opt/libpq/bin"                # psql (data bundle)
  /usr/local/bin /usr/bin /bin /usr/sbin /sbin
  $path
  "$HOME/.rd/bin"                                 # Rancher Desktop shims — after brew so versions match
)

# Drop entries that do not exist so `echo $PATH` stays honest across machines.
path=($^path(N-/))

export PATH
