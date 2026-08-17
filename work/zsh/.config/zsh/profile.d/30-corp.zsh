# 30-corp.zsh — corporate-network accommodations (profile: work)

# uv installs a small env shim; guard it — the previous config sourced this
# unconditionally and errored on any machine without uv installed that way.
[[ -r "$HOME/.local/bin/env" ]] && source "$HOME/.local/bin/env"

# ── Azure defaults ────────────────────────────────────────────────────────────
# Uncomment and set AZURE_SUBSCRIPTION_ID in ~/.zshrc.local to pin a subscription.
# [[ -n "${AZURE_SUBSCRIPTION_ID:-}" ]] && az account set --subscription "$AZURE_SUBSCRIPTION_ID" 2>/dev/null

# ── kubectl defaults ──────────────────────────────────────────────────────────
# kubectl config use-context eedev 2>/dev/null
# kubectl config set-context --current --namespace=airflow 2>/dev/null

# ── Databricks ────────────────────────────────────────────────────────────────
# DATABRICKS_HOST / DATABRICKS_TOKEN come from ~/.zshrc.local.
# Switch profiles interactively with `dbrprofile` (functions.zsh).

# ── Long-lived venvs ──────────────────────────────────────────────────────────
# Named central envs that predate per-project uvenv. `workon <TAB>` lists all of
# them; these aliases are kept only for muscle memory.
for _e in bedrock2 bedrock3 aakara lionlab mvislab; do
  alias "act.$_e"="workon $_e"
done
unset _e
