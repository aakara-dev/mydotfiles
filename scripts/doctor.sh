#!/usr/bin/env bash
# Health check. Read-only — reports problems, changes nothing.
#
#   scripts/doctor.sh              full check
#   scripts/doctor.sh --quiet      only failures and warnings
#
# Exit code is the number of hard failures, so CI can gate on it.
set -uo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QUIET=0
[[ "${1:-}" == "--quiet" ]] && QUIET=1

GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'; RED=$'\033[0;31m'
BOLD=$'\033[1m'; NC=$'\033[0m'
TILDE='~'

FAILURES=0
WARNINGS=0

pass() { [[ "$QUIET" == 1 ]] || printf '  %s✓%s %s\n' "$GREEN" "$NC" "$*"; }
warn() {
  printf '  %s!%s %s\n' "$YELLOW" "$NC" "$*"
  WARNINGS=$((WARNINGS + 1))
}
fail() {
  printf '  %s✗%s %s\n' "$RED" "$NC" "$*"
  FAILURES=$((FAILURES + 1))
}
section() { printf '\n%s%s%s\n' "$BOLD" "$*" "$NC"; }

PROFILE="$(bash "$DOTFILES_DIR/scripts/profile.sh" print 2>/dev/null || echo unknown)"

printf '%sdotfiles doctor%s   repo: %s   profile: %s\n' "$BOLD" "$NC" "$DOTFILES_DIR" "$PROFILE"

# ── Platform ──────────────────────────────────────────────────────────────────
section "Platform"
arch="$(uname -m)"
pass "macOS $(sw_vers -productVersion 2>/dev/null || echo '?') on $arch"
if command -v brew >/dev/null; then
  pass "homebrew prefix: $(brew --prefix)"
else
  fail "homebrew not on PATH"
fi

# ── Symlinks ──────────────────────────────────────────────────────────────────
section "Symlinks"
check_link() {
  local target="$1" expect_substr="$2"
  if [[ -L "$target" ]]; then
    local dest
    dest="$(readlink "$target")"
    if [[ "$dest" == *"$expect_substr"* ]]; then
      pass "${target/#$HOME/$TILDE} -> ${dest##*/dotfiles/}"
    else
      warn "${target/#$HOME/$TILDE} points outside the repo: $dest"
    fi
  elif [[ -e "$target" ]]; then
    fail "${target/#$HOME/$TILDE} is a real file, not a symlink (run: ./install.sh link)"
  else
    fail "${target/#$HOME/$TILDE} is missing (run: ./install.sh link)"
  fi
}

check_link "$HOME/.zshrc" "shared/zsh"
check_link "$HOME/.gitconfig" "shared/git"
check_link "$HOME/.config/zsh/aliases.zsh" "shared/zsh"
check_link "$HOME/.config/starship.toml" "shared/config"

if [[ "$PROFILE" == "personal" ]]; then
  check_link "$HOME/.claude/CLAUDE.md" "personal/claude"
  check_link "$HOME/.claude/settings.json" "personal/claude"
else
  check_link "$HOME/.cursor/hooks.json" "work/cursor"
  check_link "$HOME/.cursor/rules/00-core.mdc" "work/cursor"
fi

if [[ -L "$HOME/.gitconfig-profile" ]]; then
  pass "git identity default -> $(basename "$(readlink "$HOME/.gitconfig-profile")")"
else
  fail "~/.gitconfig-profile missing — git identity will be unset"
fi

# ── Agent runtime state must NOT be in the repo ───────────────────────────────
section "Agent state hygiene"
leaked=0
for d in projects todos statsig shell-snapshots sessions history.jsonl .credentials.json; do
  if git -C "$DOTFILES_DIR" ls-files --error-unmatch "personal/claude/.claude/$d" >/dev/null 2>&1; then
    fail "runtime state tracked in git: personal/claude/.claude/$d"
    leaked=1
  fi
done
((leaked == 0)) && pass "no Claude Code runtime state is tracked"

# ── Git identity ──────────────────────────────────────────────────────────────
section "Git identity"
git_name="$(git -C "$DOTFILES_DIR" config user.name 2>/dev/null || true)"
git_email="$(git -C "$DOTFILES_DIR" config user.email 2>/dev/null || true)"
if [[ -n "$git_name" && -n "$git_email" ]]; then
  pass "in this repo: $git_name <$git_email>"
else
  fail "no git identity resolves here — check ~/.gitconfig-profile"
fi

for dir in "$HOME/dev" "$HOME/onedrive"; do
  [[ -d "$dir" ]] || continue
  e="$(git -C "$dir" config user.email 2>/dev/null || git config --file "$HOME/.gitconfig" --get user.email 2>/dev/null || true)"
  [[ -n "$e" ]] && pass "$dir -> $e"
done

# ── Secrets ───────────────────────────────────────────────────────────────────
section "Secrets"
KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
if command -v sops >/dev/null; then
  pass "sops $(sops --version 2>/dev/null | head -1 | awk '{print $2}')"
else
  fail "sops not installed"
fi

if [[ -r "$KEY_FILE" ]]; then
  perms="$(stat -f '%Lp' "$KEY_FILE" 2>/dev/null)"
  if [[ "$perms" == "600" ]]; then
    pass "age key present, mode 600"
  else
    warn "age key mode is $perms — should be 600 (chmod 600 '$KEY_FILE')"
  fi
else
  fail "no age key at $KEY_FILE (run: scripts/secrets.sh init)"
fi

for scope in shared "$PROFILE"; do
  f="$DOTFILES_DIR/$scope/secrets/$scope.enc.env"
  if [[ ! -f "$f" ]]; then
    warn "$scope secrets not created yet (scripts/secrets.sh edit $scope)"
  elif (cd "$DOTFILES_DIR" && sops decrypt --input-type dotenv --output-type dotenv \
    "${f#"$DOTFILES_DIR"/}" >/dev/null 2>&1); then
    pass "$scope secrets decrypt OK"
  else
    fail "$scope secrets cannot be decrypted on this machine (add its key to .sops.yaml, then: secrets.sh rekey)"
  fi
done

if grep -q 'PLACEHOLDER' "$DOTFILES_DIR/.sops.yaml" 2>/dev/null; then
  warn ".sops.yaml still contains PLACEHOLDER keys — run scripts/secrets.sh init"
fi

# ── Plaintext secret sweep ────────────────────────────────────────────────────
section "Plaintext secret sweep"
# agent-lib/guards.py holds the detection patterns themselves, and docs/ shows
# fake examples of them — both would otherwise match every sweep forever.
hits="$(grep -rIl --exclude-dir=.git --exclude-dir=docs \
  --exclude='*.enc.env' --exclude='.gitleaks.toml' --exclude='guards.py' \
  -E 'glpat-[A-Za-z0-9_-]{20}|-----BEGIN [A-Z ]*PRIVATE KEY-----|AccountKey=[A-Za-z0-9+/=]{40}' \
  "$DOTFILES_DIR" 2>/dev/null || true)"
if [[ -n "$hits" ]]; then
  while IFS= read -r h; do fail "possible plaintext secret: ${h#"$DOTFILES_DIR"/}"; done <<<"$hits"
else
  pass "no plaintext credentials found in the repo"
fi

# The committed exports.zsh is non-secret by design, so its presence is fine —
# what matters is that it never regains a credential-shaped assignment.
tracked_exports="$(git -C "$DOTFILES_DIR" ls-files | grep -E '(^|/)exports\.zsh$' || true)"
if [[ -z "$tracked_exports" ]]; then
  pass "no tracked exports.zsh"
else
  bad=0
  while IFS= read -r ef; do
    [[ -z "$ef" ]] && continue
    if grep -qE '^\s*export\s+[A-Z_]*(TOKEN|SECRET|PASSWORD|PASS|KEY|PAT)\s*=\s*["'"'"']?[^"'"'"'[:space:]$]{8,}' \
      "$DOTFILES_DIR/$ef"; then
      fail "$ef contains what looks like a hardcoded credential"
      bad=1
    fi
  done <<<"$tracked_exports"
  ((bad == 0)) && pass "tracked exports.zsh contains no credentials"
fi

# ── Python / venvs ────────────────────────────────────────────────────────────
section "Python"
command -v uv >/dev/null && pass "uv $(uv --version | awk '{print $2}')" || fail "uv not installed"
VENV_HOME="${UV_VENV_HOME:-$HOME/.venvs}"
if [[ -d "$VENV_HOME" ]]; then
  pass "central venv store: $VENV_HOME ($(find "$VENV_HOME" -maxdepth 1 -mindepth 1 -type d | wc -l | xargs) envs)"
else
  warn "no central venv store at $VENV_HOME yet (created on first 'uvenv')"
fi

# Projects whose .venv is a real directory are being synced to the cloud.
for root in "$HOME/onedrive" "$HOME/dev"; do
  [[ -d "$root" ]] || continue
  while IFS= read -r v; do
    [[ -d "$v" && ! -L "$v" ]] && fail "in-tree venv (OneDrive-unsafe): ${v%/.venv} — run 'cd' there and 'uvenv'"
  done < <(find "$root" -maxdepth 4 -name .venv -not -path '*/.git/*' 2>/dev/null)
done

# ── Tools ─────────────────────────────────────────────────────────────────────
section "Tooling"
core=(git stow starship fzf rg fd bat eza jq yq zoxide direnv delta)
data=(duckdb dbt sqlfluff sqllineage harlequin visidata psql)
cloud=(az kubectl helm k9s terraform terraform-docs tflint)
quality=(shellcheck shfmt pre-commit gitleaks)
docs=(pandoc mkdocs dot glow)
jvm=(java sbt scala)

report_group() {
  local label="$1"
  shift
  local missing=()
  local present=0
  for t in "$@"; do
    if command -v "$t" >/dev/null; then present=$((present + 1)); else missing+=("$t"); fi
  done
  if ((${#missing[@]} == 0)); then
    pass "$label: all $present present"
  else
    warn "$label: missing ${missing[*]}"
  fi
}

report_group "core   " "${core[@]}"
report_group "data   " "${data[@]}"
report_group "cloud  " "${cloud[@]}"
report_group "quality" "${quality[@]}"
report_group "docs   " "${docs[@]}"
report_group "jvm    " "${jvm[@]}"

case "$PROFILE" in
  personal)
    command -v claude >/dev/null && pass "claude code installed" || warn "claude code not installed"
    command -v docker >/dev/null && pass "docker" || warn "docker not on PATH"
    ;;
  work)
    command -v cursor >/dev/null && pass "cursor CLI installed" || warn "cursor CLI not on PATH"
    command -v databricks >/dev/null && pass "databricks CLI" || warn "databricks CLI missing (8 aliases depend on it)"
    command -v glab >/dev/null && pass "glab" || warn "glab not installed"
    command -v nerdctl >/dev/null && pass "nerdctl (Rancher)" || warn "nerdctl not on PATH"
    ;;
esac

# ── Brew drift ────────────────────────────────────────────────────────────────
section "Homebrew drift"
if command -v brew >/dev/null; then
  for f in "$DOTFILES_DIR/shared/Brewfile" "$DOTFILES_DIR/$PROFILE/Brewfile"; do
    [[ -f "$f" ]] || continue
    if brew bundle check --file="$f" >/dev/null 2>&1; then
      pass "$(basename "$(dirname "$f")")/Brewfile satisfied"
    else
      n="$(brew bundle check --file="$f" 2>&1 | grep -c '^' || echo '?')"
      warn "$(basename "$(dirname "$f")")/Brewfile has missing packages — run: ./install.sh bootstrap"
    fi
  done
fi

# ── Shell startup cost ────────────────────────────────────────────────────────
section "Shell startup"
if command -v zsh >/dev/null; then
  start=$(python3 -c 'import time; print(int(time.time()*1000))')
  zsh -lic 'exit' >/dev/null 2>&1
  end=$(python3 -c 'import time; print(int(time.time()*1000))')
  ms=$((end - start))
  if ((ms < 400)); then
    pass "interactive shell starts in ${ms}ms"
  elif ((ms < 800)); then
    warn "interactive shell starts in ${ms}ms (budget 400ms)"
  else
    fail "interactive shell starts in ${ms}ms — investigate with: zsh -xvlic exit"
  fi
fi

# ── Summary ───────────────────────────────────────────────────────────────────
printf '\n%s─────────────────────────────────────────%s\n' "$BOLD" "$NC"
if ((FAILURES == 0 && WARNINGS == 0)); then
  printf '%sAll checks passed.%s\n' "$GREEN" "$NC"
else
  printf '%d failure(s), %d warning(s)\n' "$FAILURES" "$WARNINGS"
fi
exit "$FAILURES"
