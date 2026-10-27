# terraform.zsh — Terraform via tenv (version comes from each repo's pin).

(( $+commands[terraform] || $+commands[tenv] )) || return 0

# The plugin cache dir must exist or terraform init fails.
[[ -d "$TF_PLUGIN_CACHE_DIR" ]] || mkdir -p "$TF_PLUGIN_CACHE_DIR"

# Brew's hashicorp formula shipped _terraform; under tenv fall back to bash-style completion.
if (( ! $+functions[_terraform] )) && (( $+commands[terraform] )); then
  autoload -U +X bashcompinit && bashcompinit
  complete -o nospace -C terraform terraform
fi
