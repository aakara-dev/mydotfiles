# exports.zsh — NON-SECRET environment only. This file IS committed.
#
# Secrets do not live in this repo. Export them in ~/.zshrc.local — machine-
# local, outside the repo, never committed, loaded last by .zshrc.
#
# Nothing in this file may contain a token, password, key, or connection string.

# ── Editor / pager ────────────────────────────────────────────────────────────
export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="bat"
export BAT_THEME="Dracula"
export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# ── Language / locale ─────────────────────────────────────────────────────────
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"

# ── XDG base dirs ─────────────────────────────────────────────────────────────
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_STATE_HOME="$HOME/.local/state"

# ── Python / uv ───────────────────────────────────────────────────────────────
export PYTHONDONTWRITEBYTECODE=1
export PYTHONUNBUFFERED=1
export UV_PYTHON="3.12"
export PYENV_ROOT="$HOME/.pyenv"
# Central venv store — real venvs never live under OneDrive. See modules/python.zsh.
export UV_VENV_HOME="${UV_VENV_HOME:-$HOME/.venvs}"
export UV_VENV_DIR="$UV_VENV_HOME"   # back-compat alias

# ── JVM / Scala / Spark ───────────────────────────────────────────────────────
# Resolved lazily so a machine without a JDK does not error at shell start.
if [[ -x /usr/libexec/java_home ]]; then
  export JAVA_HOME="$(/usr/libexec/java_home -v 17 2>/dev/null)"
fi
[[ -d "$HOMEBREW_PREFIX/opt/apache-spark/libexec" ]] \
  && export SPARK_HOME="$HOMEBREW_PREFIX/opt/apache-spark/libexec"

# ── Docker / containers ───────────────────────────────────────────────────────
export DOCKER_BUILDKIT=1
export COMPOSE_DOCKER_CLI_BUILD=1
export DOCKER_SCAN_SUGGEST=false

# ── Terraform ─────────────────────────────────────────────────────────────────
# NOTE: TF_LOG is deliberately NOT set globally — it made every terraform run
# write verbose logs unconditionally. Use `tfdebug <cmd>` when you need it.
# TF_VAR_* is deliberately NOT set globally either: an exported
# TF_VAR_environment=dev silently fed every plan/apply in every repo. Set it
# per project (.envrc via direnv, or *.tfvars).
# TF_PLUGIN_CACHE_DIR is set (and created) in modules/terraform.zsh.

# ── Kubernetes ────────────────────────────────────────────────────────────────
export KUBE_EDITOR="nvim"
export K9S_CONFIG_DIR="$XDG_CONFIG_HOME/k9s"

# ── Azure ─────────────────────────────────────────────────────────────────────
export AZURE_CORE_COLLECT_TELEMETRY=false
export AZURE_CORE_OUTPUT=table

# ── GPG ───────────────────────────────────────────────────────────────────────
export GPG_TTY="$(tty)"

# ── Misc ──────────────────────────────────────────────────────────────────────
export LESS="-R"
export GREP_COLORS="mt=1;33"
