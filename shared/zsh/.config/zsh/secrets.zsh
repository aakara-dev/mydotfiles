# secrets.zsh — load sops+age encrypted env into the shell.
#
# Encrypted files are committed; the age private key never is.
#
#   DOTFILES_SECRETS_MODE=lazy     load on first use of az/databricks/... (default)
#   DOTFILES_SECRETS_MODE=cached   decrypt once, reuse until content changes
#   DOTFILES_SECRETS_MODE=eager    decrypt on every shell start, no plaintext cache
#   DOTFILES_SECRETS_MODE=off      never load
#
# Manage with:  secrets init|edit|reload|audit|status|migrate|rotate
#
# SECURITY NOTES
#   * On macOS, sops looks for the age key in
#     ~/Library/Application Support/sops/age/keys.txt — NOT the XDG path — so we
#     always export SOPS_AGE_KEY_FILE explicitly.
#   * TMPDIR on macOS is frequently /private/tmp, which is world-writable and
#     sticky. We use the per-user DARWIN_USER_TEMP_DIR instead and refuse to use
#     a cache dir that is a symlink or not owned by us.
#   * The cache is keyed by a content hash of the encrypted file AND the age key,
#     not mtime — a `git stash` or branch switch can hand back an older mtime and
#     silently serve stale secrets.

: "${DOTFILES_SECRETS_MODE:=lazy}"

# ── age key location ──────────────────────────────────────────────────────────
if [[ -z "${SOPS_AGE_KEY_FILE:-}" ]]; then
  if [[ -r "$HOME/.config/sops/age/keys.txt" ]]; then
    export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
  elif [[ -r "$HOME/Library/Application Support/sops/age/keys.txt" ]]; then
    export SOPS_AGE_KEY_FILE="$HOME/Library/Application Support/sops/age/keys.txt"
  else
    # Not yet initialised — `secrets init` will create this path.
    export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
  fi
fi

# ── cache directory (per-user, validated) ─────────────────────────────────────
_secrets_cache_dir() {
  local base d
  base="${DOTFILES_SECRET_CACHE:-$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null)}"
  [[ -z "$base" ]] && base="${XDG_RUNTIME_DIR:-$HOME/.cache}/"
  d="${base%/}/dotfiles-secrets"

  if [[ -L "$d" ]]; then
    print -u2 "secrets: refusing to use $d — it is a symlink"; return 1
  fi
  mkdir -p -m 700 -- "$d" 2>/dev/null || return 1
  if [[ ! -O "$d" ]]; then
    print -u2 "secrets: refusing to use $d — not owned by $USER"; return 1
  fi
  chmod 700 -- "$d" 2>/dev/null
  print -r -- "$d"
}

# Encrypted files that apply to the active profile, in load order.
_secrets_files() {
  local -a f=("$DOTFILES/shared/secrets/shared.enc.env")
  case "$DOTFILES_PROFILE" in
    personal) f+=("$DOTFILES/personal/secrets/personal.enc.env") ;;
    work)     f+=("$DOTFILES/work/secrets/work.enc.env") ;;
  esac
  print -rl -- ${^f}(N)
}

_secrets_decrypt() {
  sops decrypt --input-type dotenv --output-type dotenv "$1" 2>/dev/null
}

# Export KEY=value, tolerating spaces, '=' in values, and surrounding quotes.
# Deliberately does NOT `source` — a corrupted or attacker-written cache would
# otherwise be arbitrary code execution in every shell.
_secrets_export_stream() {
  local k v
  while IFS='=' read -r k v; do
    [[ -z "$k" || "$k" == \#* ]] && continue
    k="${k## }"; k="${k%% }"
    [[ "$k" == [A-Za-z_]*([A-Za-z0-9_]) ]] || continue
    v="${v%$'\r'}"
    if [[ "$v" == \"*\" ]]; then v="${v[2,-2]}"
    elif [[ "$v" == \'*\' ]]; then v="${v[2,-2]}"; fi
    export "$k=$v"
  done
}

_secrets_stamp() {
  shasum -a 256 "$1" "$SOPS_AGE_KEY_FILE" 2>/dev/null | shasum -a 256 | cut -d' ' -f1
}

_secrets_load() {
  [[ "$DOTFILES_SECRETS_MODE" == "off" ]] && return 0
  command -v sops &>/dev/null || return 0

  local enc dir cache stamp name
  for enc in $(_secrets_files); do
    name="${enc:t:r}"

    if [[ "$DOTFILES_SECRETS_MODE" == "eager" ]]; then
      _secrets_decrypt "$enc" | _secrets_export_stream \
        || print -u2 "secrets: cannot decrypt ${enc:t}"
      continue
    fi

    dir="$(_secrets_cache_dir)" || { _secrets_decrypt "$enc" | _secrets_export_stream; continue; }
    cache="$dir/$name.env"
    stamp="$(_secrets_stamp "$enc")"

    if [[ ! -r "$cache" || ! -r "$cache.stamp" || "$(<"$cache.stamp")" != "$stamp" ]]; then
      local tmp="$cache.$$"
      if ( umask 077; _secrets_decrypt "$enc" > "$tmp" ) && [[ -s "$tmp" ]]; then
        mv -f -- "$tmp" "$cache"
        ( umask 077; print -r -- "$stamp" > "$cache.stamp" )
      else
        rm -f -- "$tmp"
        print -u2 "secrets: cannot decrypt ${enc:t} (is your age key at $SOPS_AGE_KEY_FILE?)"
        continue
      fi
    fi
    _secrets_export_stream < "$cache"
  done
  export DOTFILES_SECRETS_LOADED=1
}

# ── lazy mode ─────────────────────────────────────────────────────────────────
# Most of these vars are only read by a handful of CLIs. Wrapping them costs
# nothing on shells that never touch a cloud tool.
_secrets_lazy_tools=(az databricks terraform terragrunt dbt glab gh jira kubectl helm)

_secrets_arm_lazy() {
  local c
  for c in $_secrets_lazy_tools; do
    command -v "$c" &>/dev/null || continue
    eval "$c() {
      unfunction ${_secrets_lazy_tools} 2>/dev/null
      _secrets_load
      command $c \"\$@\"
    }"
  done
}

secrets-reload() {
  local dir; dir="$(_secrets_cache_dir)" && rm -rf -- "$dir"
  unset DOTFILES_SECRETS_LOADED
  _secrets_load
  print "secrets: reloaded for profile '$DOTFILES_PROFILE'"
}

# Print variable NAMES only — never values. Safe to paste into a ticket.
secrets-audit() {
  local enc
  for enc in $(_secrets_files); do
    print "\n── ${enc:t} ──"
    _secrets_decrypt "$enc" | sed -E 's/=.*/ = <set>/' | sort
  done
}

secrets() { bash "$DOTFILES/scripts/secrets.sh" "$@"; }

case "$DOTFILES_SECRETS_MODE" in
  lazy) _secrets_arm_lazy ;;
  off)  ;;
  *)    _secrets_load ;;
esac
