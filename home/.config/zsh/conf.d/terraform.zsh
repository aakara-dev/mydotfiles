# terraform.zsh — Terraform from hashicorp/tap (brew/iac.Brewfile).

(( $+commands[terraform] )) || return 0

# The plugin cache dir must exist or terraform init fails.
[[ -d "$TF_PLUGIN_CACHE_DIR" ]] || mkdir -p "$TF_PLUGIN_CACHE_DIR"

# The tap formula ships no zsh completion; terraform's own is bash-style.
if (( ! $+functions[_terraform] )) && (( $+commands[terraform] )); then
  autoload -U +X bashcompinit && bashcompinit
  complete -o nospace -C terraform terraform
fi
