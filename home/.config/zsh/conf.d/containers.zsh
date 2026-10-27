# containers.zsh — Docker Desktop or Rancher Desktop, picked by DOTFILES_RUNTIME
# in machine.env. Both expose the same `docker` CLI (Rancher: moby engine), so
# aliases in aliases.zsh work on either machine. Completion: `docker completion zsh`,
# cached by .zshrc.

case "${DOTFILES_RUNTIME:-docker}" in
  rancher)
    if (( $+commands[nerdctl] )); then
      alias nd='nerdctl'
      alias ndk='nerdctl --namespace k8s.io'   # images used by the Rancher k3s cluster
    fi
    ;;
esac

(( $+commands[lazydocker] )) && alias lzd='lazydocker'
