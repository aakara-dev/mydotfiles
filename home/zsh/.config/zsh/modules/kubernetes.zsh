# kubernetes.zsh — kubectl, helm, k9s, kubectx

# ── kubectl completions ───────────────────────────────────────────────────────
if command -v kubectl &>/dev/null; then
  _cached_source kubectl kubectl completion zsh
  compdef k=kubectl
fi

# ── helm completions ─────────────────────────────────────────────────────────
_cached_source helm helm completion zsh

# ── kubeseal completions ─────────────────────────────────────────────────────
_cached_source kubeseal kubeseal completion zsh

# ── KUBECONFIG — merge multiple configs ────────────────────────────────────────
# Add additional kubeconfig files here separated by ':'
# export KUBECONFIG="$HOME/.kube/config:$HOME/.kube/config-aks-dev"

export KUBE_EDITOR="${EDITOR:-nvim}"

# ── k9s config ───────────────────────────────────────────────────────────────
export K9S_CONFIG_DIR="$HOME/.config/k9s"

# ── kubectx / kubens completions ─────────────────────────────────────────────
# Installed via Homebrew, completions picked up automatically.
