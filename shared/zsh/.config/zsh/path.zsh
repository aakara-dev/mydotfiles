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

export PNPM_HOME="$HOME/Library/pnpm"              # pnpm's global bin dir on macOS

typeset -gU path  # deduplicate, preserving first occurrence
# -g is required: this file is sourced from inside the _load() function in
# .zshrc, so a bare `typeset -U path` would shadow path/PATH as LOCAL to
# that function call — the whole PATH built below would vanish the instant
# _load() returns, leaving whatever minimal PATH path_helper set up (no
# ~/.local/bin, ~/.cargo/bin, etc). That's why a new terminal window needs
# `claude` on PATH manually even though this file looks correct.

path=(
  "$HOME/.local/bin"                              # uv tools, pipx, ad-hoc scripts
  "$HOME/.cargo/bin"                              # Rust
  "$HOME/.uv/bin"                                 # uv-managed tool shims
  "$PNPM_HOME/bin"
  "$HOMEBREW_PREFIX/bin"
  "$HOMEBREW_PREFIX/sbin"
  "$HOMEBREW_PREFIX/opt/libpq/bin"                # psql/pg_dump without full postgres
  "$HOMEBREW_PREFIX/opt/mysql-client/bin"
  "$HOMEBREW_PREFIX/opt/openjdk@17/bin"           # Scala/Spark toolchain
  "$HOME/.pyenv/bin"
  "$HOME/.pyenv/shims"
  "$HOME/go/bin"
  "$HOME/.krew/bin"                               # kubectl plugins
  /usr/local/bin /usr/bin /bin /usr/sbin /sbin
  $path
)

# Drop entries that do not exist so `echo $PATH` stays honest across machines.
path=($^path(N-/))

export PATH
