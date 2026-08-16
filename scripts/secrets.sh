#!/usr/bin/env bash
# Manage sops+age encrypted secrets.
#
#   secrets.sh init                 generate this machine's age key, print its public half
#   secrets.sh edit <scope>         decrypt → $EDITOR → re-encrypt  (scope: shared|personal|work)
#   secrets.sh audit [scope]        list variable NAMES only, never values
#   secrets.sh status               show key location, scopes, and decryptability
#   secrets.sh migrate <file>       import a legacy plaintext exports.zsh into a scope
#   secrets.sh rekey                re-wrap every file after adding a recipient
#   secrets.sh reload               drop the shell cache
#
# The age private key lives at ~/.config/sops/age/keys.txt and is NEVER committed.
# On macOS sops defaults to ~/Library/Application Support/sops/age/keys.txt, so we
# always export SOPS_AGE_KEY_FILE explicitly rather than relying on the default.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
export SOPS_AGE_KEY_FILE="$KEY_FILE"

YELLOW=$'\033[1;33m'; GREEN=$'\033[0;32m'; RED=$'\033[0;31m'; NC=$'\033[0m'
info() { printf '%s[info]%s  %s\n' "$YELLOW" "$NC" "$*"; }
ok() { printf '%s[ok]%s    %s\n' "$GREEN" "$NC" "$*"; }
err() { printf '%s[err]%s   %s\n' "$RED" "$NC" "$*" >&2; }

need() {
  command -v "$1" >/dev/null || {
    err "$1 not found — brew install $1"
    exit 1
  }
}

scope_file() {
  case "$1" in
    shared) echo "$DOTFILES_DIR/shared/secrets/shared.enc.env" ;;
    personal) echo "$DOTFILES_DIR/personal/secrets/personal.enc.env" ;;
    work) echo "$DOTFILES_DIR/work/secrets/work.enc.env" ;;
    *)
      err "Unknown scope '$1' (expected: shared, personal, work)"
      exit 1
      ;;
  esac
}

cmd_init() {
  need age-keygen
  if [[ -r "$KEY_FILE" ]]; then
    info "Key already exists at $KEY_FILE"
  else
    mkdir -p -m 700 "$(dirname "$KEY_FILE")"
    (umask 077 && age-keygen -o "$KEY_FILE" 2>/dev/null)
    chmod 600 "$KEY_FILE"
    ok "Generated $KEY_FILE"
  fi

  local pub
  pub="$(grep -m1 '^# public key: ' "$KEY_FILE" | sed 's/^# public key: //')"

  cat <<EOF

  ┌─ This machine's age PUBLIC key ────────────────────────────────────────────┐

    $pub

  └────────────────────────────────────────────────────────────────────────────┘

  Next steps:
    1. Paste it into $DOTFILES_DIR/.sops.yaml under the right anchor.
    2. Re-wrap existing files so this machine can decrypt them:
         scripts/secrets.sh rekey
    3. Commit .sops.yaml and the re-wrapped *.enc.env files.

  The PRIVATE key stays at $KEY_FILE and must never be committed.
  Back it up somewhere safe — without it, encrypted secrets are unrecoverable.

EOF
}

cmd_edit() {
  need sops
  local scope="${1:?Usage: secrets.sh edit <shared|personal|work>}"
  local file
  file="$(scope_file "$scope")"

  if [[ ! -r "$KEY_FILE" ]]; then
    err "No age key at $KEY_FILE — run: scripts/secrets.sh init"
    exit 1
  fi

  mkdir -p "$(dirname "$file")"

  if [[ ! -f "$file" ]]; then
    info "Creating $file"
    local seed
    seed="$(mktemp)"
    cat >"$seed" <<'SEED'
# Secrets for this scope, in dotenv format: KEY=value
#
# Keys stay in cleartext after encryption (so diffs stay reviewable); only the
# values and comments are encrypted.
#
# Quote numeric values ("5432") — sops has historically mishandled bare numbers
# in dotenv output.
SEED
    ( cd "$DOTFILES_DIR" && sops encrypt --input-type dotenv --output-type dotenv \
        "$seed" > "$file" )
    rm -f "$seed"
  fi

  # A GUI editor must block, or sops re-encrypts an empty buffer.
  case "${EDITOR:-}" in
    *code | *cursor | *zed) export EDITOR="$EDITOR --wait" ;;
  esac

  ( cd "$DOTFILES_DIR" && sops edit "${file#"$DOTFILES_DIR"/}" )
  ok "Saved $scope"
  info "Run 'secrets reload' in any open shell to pick up the change."
}

cmd_audit() {
  need sops
  local scopes=("${1:-shared}" )
  [[ $# -eq 0 ]] && scopes=(shared personal work)

  local scope file
  for scope in "${scopes[@]}"; do
    file="$(scope_file "$scope")"
    [[ -f "$file" ]] || continue
    printf '\n── %s ──\n' "$scope"
    ( cd "$DOTFILES_DIR" && sops decrypt --input-type dotenv --output-type dotenv \
        "${file#"$DOTFILES_DIR"/}" 2>/dev/null ) \
      | grep -vE '^\s*(#|$)' | sed -E 's/=.*/ = <set>/' | sort \
      || err "  cannot decrypt (missing key for this scope?)"
  done
  echo
}

cmd_status() {
  echo "age key file : $KEY_FILE"
  if [[ -r "$KEY_FILE" ]]; then
    ok "  present ($(stat -f '%Sp' "$KEY_FILE" 2>/dev/null || echo '?'))"
    grep -m1 '^# public key: ' "$KEY_FILE" | sed 's/^# public key: /  public : /'
  else
    err "  missing — run: scripts/secrets.sh init"
  fi

  echo
  echo "scopes:"
  local scope file
  for scope in shared personal work; do
    file="$(scope_file "$scope")"
    if [[ ! -f "$file" ]]; then
      printf '  %-9s %s\n' "$scope" "not created"
    elif ( cd "$DOTFILES_DIR" && sops decrypt --input-type dotenv --output-type dotenv \
             "${file#"$DOTFILES_DIR"/}" >/dev/null 2>&1 ); then
      printf '  %-9s %sdecryptable%s (%s vars)\n' "$scope" "$GREEN" "$NC" \
        "$( ( cd "$DOTFILES_DIR" && sops decrypt --input-type dotenv --output-type dotenv \
              "${file#"$DOTFILES_DIR"/}" 2>/dev/null ) | grep -cE '^[A-Za-z_]' || echo 0)"
    else
      printf '  %-9s %sNOT decryptable on this machine%s\n' "$scope" "$RED" "$NC"
    fi
  done
}

# Import a legacy plaintext exports.zsh. Values are piped straight into sops and
# are never echoed to the terminal or written to an intermediate plaintext file
# inside the repo.
cmd_migrate() {
  need sops
  local src="${1:?Usage: secrets.sh migrate <path-to-legacy-exports.zsh> [scope]}"
  local scope="${2:-work}"
  local dest
  dest="$(scope_file "$scope")"

  [[ -r "$src" ]] || {
    err "Cannot read $src"
    exit 1
  }

  local tmp
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  chmod 600 "$tmp"

  # Strip `export `, keep KEY=value, drop comments and blank lines.
  sed -nE 's/^[[:space:]]*export[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)=(.*)$/\1=\2/p' \
    "$src" >"$tmp"

  local count
  count="$(grep -cE '^[A-Za-z_]' "$tmp" || echo 0)"
  info "Found $count variables in $src"
  info "Variable names (values not shown):"
  sed -E 's/=.*//' "$tmp" | sort | sed 's/^/    /'

  echo
  read -r -p "Encrypt these into $scope? [y/N] " reply
  [[ "$reply" == [yY]* ]] || {
    info "Aborted."
    exit 0
  }

  mkdir -p "$(dirname "$dest")"
  ( cd "$DOTFILES_DIR" && sops encrypt --input-type dotenv --output-type dotenv "$tmp" >"$dest" )
  ok "Wrote $dest"

  cat <<EOF

  IMPORTANT — these credentials existed in plaintext on disk. Treat them as
  compromised and rotate them. See docs/secret-rotation.md.

  Once you have verified 'secrets audit $scope', delete the original:
      rm -P "$src"

EOF
}

cmd_rekey() {
  need sops
  info "Re-wrapping the data key on every *.enc.env (values are not re-encrypted)"
  local f
  while IFS= read -r f; do
    ( cd "$DOTFILES_DIR" && sops updatekeys -y "${f#"$DOTFILES_DIR"/}" ) \
      && ok "  ${f#"$DOTFILES_DIR"/}" \
      || err "  ${f#"$DOTFILES_DIR"/} — failed (do you hold a current key?)"
  done < <(find "$DOTFILES_DIR" -name '*.enc.env' -not -path '*/.git/*')
}

cmd_reload() {
  local dir
  dir="$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null || echo "${TMPDIR:-/tmp}/")dotfiles-secrets"
  rm -rf "$dir"
  ok "Cache cleared ($dir). Run 'secrets-reload' inside your shell to re-export."
}

case "${1:-status}" in
  init) cmd_init ;;
  edit) shift; cmd_edit "$@" ;;
  audit) shift; cmd_audit "$@" ;;
  status) cmd_status ;;
  migrate) shift; cmd_migrate "$@" ;;
  rekey) cmd_rekey ;;
  reload) cmd_reload ;;
  -h | --help) sed -n '2,20p' "$0" | sed 's/^# \?//' ;;
  *)
    err "Unknown command '$1'"
    sed -n '2,20p' "$0" | sed 's/^# \?//'
    exit 1
    ;;
esac
