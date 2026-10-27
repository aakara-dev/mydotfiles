# kubernetes.zsh — kubectl/helm completions come from brew site-functions.
# Aliases live in aliases.zsh; fzf pickers in functions.zsh.

(( $+commands[kubectl] )) || return 0

compdef k=kubectl
if (( $+commands[kubecolor] )); then
  alias kubectl='kubecolor'
  compdef kubecolor=kubectl
fi

# Merge extra kubeconfigs here (or in ~/.zshrc.local), e.g. one per AKS cluster:
# export KUBECONFIG="$HOME/.kube/config:$HOME/.kube/aks-dev"

# Validate manifests offline: kval deploy.yaml | helm template . | kval -
(( $+commands[kubeconform] )) && kval() { kubeconform -strict -summary -ignore-missing-schemas "${@:--}"; }
