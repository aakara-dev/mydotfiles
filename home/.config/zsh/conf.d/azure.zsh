# azure.zsh — az / azd. Completions: the azure-cli cask ships _az in brew
# site-functions; azd is in the .zshrc completion cache. Telemetry is off in exports.zsh.

if (( $+commands[azd] )); then
  alias azdu='azd up'
  alias azdp='azd provision --preview'
  alias azde='azd env list'
fi
