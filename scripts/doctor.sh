#!/usr/bin/env bash
# Health check. Read-only — reports problems, changes nothing.
#
#   scripts/doctor.sh            full check
#   scripts/doctor.sh --quiet    only failures and warnings
#
# Exit code is the number of hard failures, so CI can gate on it.
set -uo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
source "$DOTFILES_DIR/scripts/lib.sh"
QUIET=0
[[ "${1:-}" == "--quiet" ]] && QUIET=1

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

if [[ ! -r "$MACHINE_ENV" ]]; then
  printf '%sdotfiles doctor%s  no %s yet — run ./install.sh\n' "$BOLD" "$NC" "${MACHINE_ENV/#$HOME/$TILDE}"
  exit 1
fi
load_machine_env
printf '%sdotfiles doctor%s  %s\n  bundles: %s | runtime: %s | ai: %s | identity: %s\n' "$BOLD" "$NC" \
  "$DOTFILES_DIR" "$DOTFILES_BUNDLES" "$DOTFILES_RUNTIME" "$DOTFILES_AI" "$DOTFILES_IDENTITY"

# ── Machine ───────────────────────────────────────────────────────────────────
section "Machine"
if is_managed_mac; then pass "managed (Jamf/MDM) Mac"; else pass "unmanaged Mac"; fi
if is_admin; then pass "$USER is an admin"; else pass "$USER is a standard user right now (casks -> ~/Applications)"; fi
[[ -n "$DOTFILES_SKIP" ]] && pass "skipped by policy: $DOTFILES_SKIP"
if [[ -n "${CORP_CA_BUNDLE:-}" ]]; then
  if [[ -r "$CORP_CA_BUNDLE" ]]; then
    pass "CA bundle: ${CORP_CA_BUNDLE/#$HOME/$TILDE}"
  else
    fail "CORP_CA_BUNDLE=${CORP_CA_BUNDLE/#$HOME/$TILDE} is missing (run: ./install.sh bootstrap)"
  fi
fi
apply_corp_ca
if curl -fsS -o /dev/null --max-time 10 https://formulae.brew.sh/api/formula.jws.json 2>/dev/null; then
  pass "HTTPS to Homebrew works"
else
  warn "HTTPS to formulae.brew.sh failed — proxy/TLS? (set CORP_CA_BUNDLE in machine.env)"
fi

# ── Links ─────────────────────────────────────────────────────────────────────
section "Links"
check_link() {
  local target="$1" expect="$2" dest
  if [[ -L "$target" ]]; then
    dest="$(realpath "$target" 2>/dev/null || true)"
    if [[ "$dest" == "$DOTFILES_DIR/$expect"* ]]; then
      pass "${target/#$HOME/$TILDE}"
    else
      warn "${target/#$HOME/$TILDE} -> ${dest:-<broken>} (expected $expect; run ./install.sh link)"
    fi
  elif [[ -e "$target" ]]; then
    fail "${target/#$HOME/$TILDE} is a real file, not a link (run ./install.sh link)"
  else
    fail "${target/#$HOME/$TILDE} is missing (run ./install.sh link)"
  fi
}
check_link "$HOME/.zshrc" "home/.zshrc"
check_link "$HOME/.config/zsh/aliases.zsh" "home/"
check_link "$HOME/.gitconfig" "home/.gitconfig"
check_link "$HOME/.config/starship.toml" "home/"
if uses_ai claude; then
  check_link "$HOME/.claude/CLAUDE.md" "agents/AGENTS.md"
  check_link "$HOME/.claude/settings.json" "agents/claude/"
  check_link "$HOME/.claude/skills/python" "agents/skills/python"
fi
if uses_ai cursor; then
  check_link "$HOME/.cursor/hooks.json" "agents/cursor/"
  check_link "$HOME/.cursor/skills/python" "agents/skills/python"
  core="$HOME/.cursor/rules/00-core.mdc"
  expected="$(mktemp -t 00-core)"
  bash "$DOTFILES_DIR/scripts/gen-cursor-rules.sh" "$expected"
  if [[ -f "$core" ]] && diff -q "$expected" "$core" >/dev/null; then
    pass "${core/#$HOME/$TILDE} matches agents/AGENTS.md"
  else
    warn "${core/#$HOME/$TILDE} is missing or stale (run ./install.sh link)"
  fi
  rm -f "$expected"
fi
broken="$(find "$HOME/.config/zsh" "$HOME/.claude/hooks" "$HOME/.claude/skills" "$HOME/.cursor/hooks" \
  "$HOME/.cursor/rules" "$HOME/.cursor/skills" -maxdepth 2 -type l ! -exec test -e {} \; -print 2>/dev/null)"
if [[ -n "$broken" ]]; then
  while IFS= read -r b; do fail "broken link: ${b/#$HOME/$TILDE}"; done <<<"$broken"
else
  pass "no broken links in managed directories"
fi

# ── Git identity ──────────────────────────────────────────────────────────────
section "Git identity"
name="$(git -C "$DOTFILES_DIR" config user.name 2>/dev/null || true)"
email="$(git -C "$DOTFILES_DIR" config user.email 2>/dev/null || true)"
if [[ -n "$name" && -n "$email" ]]; then
  pass "in this repo: $name <$email>"
else
  fail "no git identity resolves here — check ~/.gitconfig-profile"
fi

# ── Secret hygiene ────────────────────────────────────────────────────────────
section "Secret hygiene"
# guards.py and its tests contain the detection patterns themselves.
hits="$(git -C "$DOTFILES_DIR" grep -lIE \
  'glpat-[A-Za-z0-9_-]{20}|-----BEGIN [A-Z ]*PRIVATE KEY-----|AccountKey=[A-Za-z0-9+/=]{40}' \
  -- ':!agents/lib/' ':!docs/' ':!.gitleaks.toml' 2>/dev/null || true)"
if [[ -n "$hits" ]]; then
  while IFS= read -r h; do fail "possible plaintext secret: $h"; done <<<"$hits"
else
  pass "no plaintext credentials tracked in the repo"
fi
for d in projects todos sessions history.jsonl .credentials.json skills/synced; do
  if git -C "$DOTFILES_DIR" ls-files --error-unmatch "agents/claude/.claude/$d" >/dev/null 2>&1; then
    fail "agent runtime state tracked in git: agents/claude/.claude/$d"
  fi
done

# ── Tools ─────────────────────────────────────────────────────────────────────
section "Tools"
report() {
  local label="$1" missing=() t
  shift
  for t in "$@"; do is_skipped "$t" || command -v "$t" >/dev/null || missing+=("$t"); done
  if ((${#missing[@]} == 0)); then pass "$label"; else warn "$label: missing ${missing[*]}"; fi
}
report core git stow starship fzf rg fd bat eza jq yq zoxide direnv delta gh glab uv pre-commit gitleaks shellcheck
has_bundle tui && report tui zellij yazi atuin btm lazygit lazydocker xh jless
has_bundle azure && report azure az azd kubelogin azcopy
has_bundle k8s && report k8s kubectl kubectx helm stern kubeconform k9s kubeseal
has_bundle iac && report iac terraform terraform-docs hadolint trivy
if has_bundle data; then
  report data duckdb databricks dbt sqlfluff
  # /usr/bin/java is a stub that exists without any JDK; check for a real one.
  if [[ -d "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/openjdk@17" ]] || /usr/libexec/java_home >/dev/null 2>&1; then
    pass "data: JDK"
  else
    warn "data: no JDK (PySpark needs one) — run: ./install.sh bootstrap"
  fi
fi
uses_ai claude && report "ai: claude" claude
uses_ai cursor && report "ai: cursor" cursor
case "$DOTFILES_RUNTIME" in
  docker) app_installed Docker && pass "runtime: Docker Desktop" || warn "runtime: Docker Desktop not installed" ;;
  rancher) app_installed "Rancher Desktop" && pass "runtime: Rancher Desktop" || warn "runtime: Rancher Desktop not installed" ;;
esac

# ── Homebrew drift ────────────────────────────────────────────────────────────
section "Homebrew"
if command -v brew >/dev/null; then
  combined="$(combined_brewfile)"
  if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --file="$combined" >/dev/null 2>&1; then
    pass "all selected bundles satisfied"
  else
    warn "selected bundles have missing packages — run: ./install.sh bootstrap"
  fi
  rm -f "$combined"
  drift_out="$(bash "$DOTFILES_DIR/scripts/drift.sh" 2>/dev/null)"
  drift_n="$(grep -cE '^ +(brew|cask)  ' <<<"$drift_out" || true)"
  if ((drift_n == 0)); then
    pass "no packages installed outside the Brewfiles"
  else
    warn "$drift_n package(s) installed outside the Brewfiles — run: ./install.sh drift"
  fi
  if [[ -n "$(find "$HOMEBREW_PREFIX/share" -maxdepth 0 -perm -g+w 2>/dev/null)" ]]; then
    warn "$HOMEBREW_PREFIX/share is group-writable; compinit will complain (fix: chmod go-w \"$HOMEBREW_PREFIX/share\")"
  fi
else
  fail "homebrew not on PATH"
fi

# ── Python ────────────────────────────────────────────────────────────────────
section "Python"
for root in "$HOME/onedrive" "$HOME/dev"; do
  [[ -d "$root" ]] || continue
  while IFS= read -r v; do
    [[ -d "$v" && ! -L "$v" ]] && fail "in-tree venv (OneDrive-unsafe): ${v%/.venv} — cd there and run 'uvenv'"
  done < <(find "$root" -maxdepth 4 -name .venv -not -path '*/.git/*' 2>/dev/null)
done
pass "venv scan done (central store: ${UV_VENV_HOME:-$HOME/.venvs})"

# ── Shell startup ─────────────────────────────────────────────────────────────
section "Shell startup"
start=$(python3 -c 'import time; print(int(time.time()*1000))')
zsh -ic 'exit' >/dev/null 2>&1
end=$(python3 -c 'import time; print(int(time.time()*1000))')
ms=$((end - start))
if ((ms < 200)); then
  pass "interactive shell starts in ${ms}ms"
elif ((ms < 400)); then
  warn "interactive shell starts in ${ms}ms (budget 200ms) — profile with: zsh -xic exit"
else
  fail "interactive shell starts in ${ms}ms — profile with: zsh -xic exit"
fi

printf '\n%d failure(s), %d warning(s)\n' "$FAILURES" "$WARNINGS"
exit "$FAILURES"
