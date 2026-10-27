# docker.zsh — Docker and Docker Compose

export DOCKER_BUILDKIT=1
export COMPOSE_DOCKER_CLI_BUILD=1

# Suppress the Docker Desktop upgrade nag
export DOCKER_SCAN_SUGGEST=false

# ── Completions ───────────────────────────────────────────────────────────────
# Docker Desktop (personal) installs completions into /Applications/Docker.app.
# Rancher Desktop ships nerdctl instead — see the Rancher section below.
_docker_comp="/Applications/Docker.app/Contents/Resources/etc"
[[ -f "$_docker_comp/docker.zsh-completion" ]] && \
  source "$_docker_comp/docker.zsh-completion"
[[ -f "$_docker_comp/docker-compose.zsh-completion" ]] && \
  source "$_docker_comp/docker-compose.zsh-completion"
unset _docker_comp

# ── Rancher Desktop ───────────────────────────────────────────────────────────
# Rancher ships a docker-compatible CLI plus nerdctl in a per-user shim dir.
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
