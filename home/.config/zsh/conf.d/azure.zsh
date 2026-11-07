# azure.zsh — az / azd. Completions: the azure-cli cask ships _az in brew
# site-functions; azd is in the .zshrc completion cache. Telemetry is off in exports.zsh.

if (( $+commands[azd] )); then
  alias azdu='azd up'
  alias azdp='azd provision --preview'
  alias azde='azd env list'
fi

# Fetch AKS credentials and convert them for Entra ID auth via the az login
# token (kubelogin from the azure/kubelogin tap): aksget <resource-group> <cluster> [subscription]
if (( $+commands[az] )); then
  aksget() {
    local rg="${1:?Usage: aksget <resource-group> <cluster> [subscription]}"
    local cluster="${2:?Usage: aksget <resource-group> <cluster> [subscription]}"
    local -a sub
    [[ -n "${3:-}" ]] && sub=(--subscription "$3")
    az aks get-credentials -g "$rg" -n "$cluster" "${sub[@]}" --overwrite-existing || return
    if (( $+commands[kubelogin] )); then
      kubelogin convert-kubeconfig -l azurecli
    fi
    kubectl config current-context
  }
fi
