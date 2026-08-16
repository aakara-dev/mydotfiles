# python.zsh — Python, uv, pyenv + central venvs outside OneDrive

# ── pyenv ─────────────────────────────────────────────────────────────────────
if command -v pyenv &>/dev/null; then
  export PYENV_ROOT="$HOME/.pyenv"
  eval "$(pyenv init --path)"
  eval "$(pyenv init -)"
fi

# ── uv shell completions ───────────────────────────────────────────────────────
command -v uv &>/dev/null && eval "$(uv generate-shell-completion zsh)" 2>/dev/null

# ── Virtual env prompt indicator (when not using Starship) ────────────────────
export VIRTUAL_ENV_DISABLE_PROMPT=1

# ── pip / uv defaults ─────────────────────────────────────────────────────────
export PIP_REQUIRE_VIRTUALENV=true
export UV_SYSTEM_PYTHON=false

# Real venvs live here (NOT under OneDrive). Projects only keep a .venv symlink.
export UV_VENV_HOME="${UV_VENV_HOME:-$HOME/.venvs}"
# Back-compat with older local configs
export UV_VENV_DIR="${UV_VENV_DIR:-$UV_VENV_HOME}"

autoload -U add-zsh-hook

# Resolve a path to its physical location (symlinks → real dir)
_uv_phys() {
  local p="$1"
  [[ -e "$p" ]] || { print -r -- "$p"; return; }
  (cd "$p" 2>/dev/null && pwd -P) || readlink -f "$p" 2>/dev/null || print -r -- "$p"
}

# Walk up from $PWD for project root that declares a venv
_uv_find_project_root() {
  local dir="$PWD"
  while [[ -n "$dir" && "$dir" != "/" ]]; do
    if [[ -f "$dir/.venv/bin/activate" || -f "$dir/.uv/venv-path" ]]; then
      print -r -- "$dir"
      return 0
    fi
    dir="${dir:h}"
  done
  return 1
}

# Resolve activate script + physical venv path for a project root
_uv_resolve_venv() {
  local root="$1"
  local target="" activate=""

  if [[ -f "$root/.venv/bin/activate" ]]; then
    activate="$root/.venv/bin/activate"
    target="$(_uv_phys "$root/.venv")"
  elif [[ -f "$root/.uv/venv-path" ]]; then
    target="$(<"$root/.uv/venv-path")"
    target="${target%%$'\n'}"
    activate="$target/bin/activate"
  fi

  [[ -n "$activate" && -f "$activate" ]] || return 1
  print -r -- "$activate|$target"
}

# Auto-activate nearest project venv; keep it in subdirs; drop only when leaving project
_auto_activate_venv() {
  local root info activate target current

  if root="$(_uv_find_project_root)"; then
    info="$(_uv_resolve_venv "$root")" || return 0
    activate="${info%%|*}"
    target="${info#*|}"
    current=""
    [[ -n "$VIRTUAL_ENV" ]] && current="$(_uv_phys "$VIRTUAL_ENV")"

    if [[ "$current" != "$target" ]]; then
      # shellcheck disable=SC1090
      source "$activate"
      export UV_PROJECT_ROOT="$root"
      export UV_PYTHON="$target/bin/python"
    else
      export UV_PROJECT_ROOT="$root"
    fi
    return 0
  fi

  # Left every project tree that owns a venv → deactivate auto-activated env only
  if [[ -n "$VIRTUAL_ENV" && -n "${UV_PROJECT_ROOT:-}" ]]; then
    if typeset -f deactivate >/dev/null 2>&1; then
      deactivate
    else
      unset VIRTUAL_ENV
    fi
    unset UV_PROJECT_ROOT UV_PYTHON
  fi
}

add-zsh-hook chpwd _auto_activate_venv
# Activate for the shell's starting directory too
_auto_activate_venv

# ── Completion for `workon <env>` over the central venv store ─────────────────
_workon_complete() {
  local home="${UV_VENV_HOME:-$HOME/.venvs}"
  [[ -d "$home" ]] || return
  local -a envs
  envs=("$home"/*(N/:t))
  _describe 'central venv' envs
}
compdef _workon_complete workon
