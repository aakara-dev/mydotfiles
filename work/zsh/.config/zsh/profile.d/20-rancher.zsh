# 20-rancher.zsh — Rancher Desktop container runtime (profile: work)
#
# The work machine uses Rancher Desktop, not Docker Desktop. Rancher provides a
# docker-compatible CLI plus nerdctl. Its shim directory is per-user, so it is
# resolved from $HOME rather than hardcoded (the previous config had an absolute
# corporate home path baked in, which broke on every other machine).

if [[ -d "$HOME/.rd/bin" ]]; then
  path=("$HOME/.rd/bin" $path)
  export PATH
fi

if command -v nerdctl &>/dev/null; then
  alias nd='nerdctl'
  alias ndps='nerdctl ps'
  alias ndi='nerdctl images'
  alias ndb='nerdctl build'
  # Rancher runs containerd in a namespace; k8s.io is where cluster images live.
  alias ndk='nerdctl --namespace k8s.io'
fi

# Rancher Desktop bundles its own kubectl/helm/nerdctl — prefer those on this box.
[[ -d "$HOME/.rd/bin" ]] && export RANCHER_DESKTOP=1
