# exports.zsh — NON-SECRET environment only. This file IS committed.
# Secrets go in ~/.zshrc.local (machine-local, never committed, loaded last).

# ── Editor / pager ────────────────────────────────────────────────────────────
export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="less"
export LESS="-R"
export BAT_THEME="Dracula"
export MANPAGER="sh -c 'col -bx | bat -l man -p'"
export KUBE_EDITOR="nvim"
export GIT_EDITOR="nvim"

# ── Locale / XDG ──────────────────────────────────────────────────────────────
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_STATE_HOME="$HOME/.local/state"

# ── Python / uv ───────────────────────────────────────────────────────────────
export PYTHONDONTWRITEBYTECODE=1
export PYTHONUNBUFFERED=1
export UV_PYTHON_DEFAULT="3.12"
export UV_PYTHON="$UV_PYTHON_DEFAULT"
export PIP_REQUIRE_VIRTUALENV=true
export VIRTUAL_ENV_DISABLE_PROMPT=1
# Central venv store — real venvs never live under OneDrive. See conf.d/python.zsh.
export UV_VENV_HOME="${UV_VENV_HOME:-$HOME/.venvs}"

# ── Containers ────────────────────────────────────────────────────────────────
export DOCKER_BUILDKIT=1
export COMPOSE_DOCKER_CLI_BUILD=1

# ── direnv ────────────────────────────────────────────────────────────────────
export DIRENV_LOG_FORMAT=""          # silence "loading .envrc" chatter on every cd

# ── Terraform ─────────────────────────────────────────────────────────────────
# No TF_LOG and no TF_VAR_* globals: they silently change every run. Use `tfdebug`.
export TF_PLUGIN_CACHE_DIR="$XDG_CACHE_HOME/terraform/plugin-cache"

# ── Kubernetes / Azure ────────────────────────────────────────────────────────
export K9S_CONFIG_DIR="$XDG_CONFIG_HOME/k9s"
export AZURE_CORE_COLLECT_TELEMETRY=false
export AZURE_CORE_OUTPUT=table
export AZURE_DEV_COLLECT_TELEMETRY=no   # azd

# ── Homebrew ──────────────────────────────────────────────────────────────────
export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_ENV_HINTS=1

# Same app folder for `brew install --cask` and `brew upgrade` as bootstrap uses;
# when they disagree, upgrades fail with "It seems there is already an App at …".
if [[ -n "${DOTFILES_APPDIR:-}" ]]; then
  export HOMEBREW_CASK_OPTS="--appdir=$DOTFILES_APPDIR"
fi

# ── Corporate TLS inspection (set CORP_CA_BUNDLE in machine.env) ──────────────
# Zscaler/Netskope-style proxies re-sign TLS; tools that ship their own CA store
# (Python/uv, az, node, git) need the corporate root explicitly.
if [[ -n "${CORP_CA_BUNDLE:-}" && -r "$CORP_CA_BUNDLE" ]]; then
  export SSL_CERT_FILE="$CORP_CA_BUNDLE"
  export REQUESTS_CA_BUNDLE="$CORP_CA_BUNDLE"
  export CURL_CA_BUNDLE="$CORP_CA_BUNDLE"
  export NODE_EXTRA_CA_CERTS="$CORP_CA_BUNDLE"
  export GIT_SSL_CAINFO="$CORP_CA_BUNDLE"
  export UV_NATIVE_TLS=1
fi
