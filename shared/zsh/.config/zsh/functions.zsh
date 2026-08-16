# ─────────────────────────────────────────────────────────────────────────────
#  functions.zsh — reusable shell functions
# ─────────────────────────────────────────────────────────────────────────────

# ── File system ───────────────────────────────────────────────────────────────

# mkdir and cd into it
mkcd() { mkdir -p "$@" && cd "$_"; }

# Search and cd into a directory with fzf
fcd() {
  local dir
  dir=$(fd --type d --hidden --follow --exclude .git 2>/dev/null | fzf +m) && cd "$dir"
}

# Find a file and open in editor
fvim() {
  local file
  file=$(fzf --preview 'bat --style=numbers --color=always {}') && ${EDITOR:-nvim} "$file"
}

# Quick extract — handles many archive formats
extract() {
  if [[ -f "$1" ]]; then
    case "$1" in
      *.tar.bz2)  tar xjf "$1"  ;;
      *.tar.gz)   tar xzf "$1"  ;;
      *.tar.xz)   tar xJf "$1"  ;;
      *.bz2)      bunzip2 "$1"  ;;
      *.rar)      unrar x "$1"  ;;
      *.gz)       gunzip "$1"   ;;
      *.tar)      tar xf "$1"   ;;
      *.tbz2)     tar xjf "$1"  ;;
      *.tgz)      tar xzf "$1"  ;;
      *.zip)      unzip "$1"    ;;
      *.Z)        uncompress "$1" ;;
      *.7z)       7z x "$1"    ;;
      *)          echo "'$1' cannot be extracted via extract()" ;;
    esac
  else
    echo "'$1' is not a valid file"
  fi
}

# ── Git ───────────────────────────────────────────────────────────────────────

# Interactive branch switcher using fzf (named fbr to avoid conflict with omz git plugin's gbr alias)
fbr() {
  local branch
  branch=$(git branch --all | grep -v HEAD | sed 's/.* //' | sed 's#remotes/[^/]*/##' | \
    sort -u | fzf --ansi) && git checkout "$branch"
}

# Create and push a new branch
gnew() {
  [[ -z "$1" ]] && { echo "Usage: gnew <branch-name>"; return 1; }
  git checkout -b "$1" && git push -u origin "$1"
}

# Delete merged local branches (renamed from gclean — omz git plugin owns that alias)
gprune() {
  git branch --merged | grep -v '\*\|main\|master\|develop' | xargs -n 1 git branch -d
}

# Git log with fzf preview (renamed from glog — omz git plugin owns that alias)
flog() {
  git log --oneline --color=always | \
    fzf --ansi --no-sort --reverse --preview 'git show --color=always {1}' | \
    awk '{print $1}' | xargs -I{} git show {}
}

# Show which files changed between branches
gdiff() {
  git diff "${1:-main}...${2:-HEAD}" --name-only
}

# ── Azure ─────────────────────────────────────────────────────────────────────

# Switch Azure subscription interactively
azswitch() {
  local sub
  sub=$(az account list --query '[].{name:name,id:id}' -o tsv 2>/dev/null | \
    fzf --prompt="Select subscription: " | awk '{print $2}')
  [[ -n "$sub" ]] && az account set --subscription "$sub" && az account show --query name -o tsv
}

# Get a resource's details (fuzzy pick resource group then resource)
azget() {
  local rg resource
  rg=$(az group list --query '[].name' -o tsv | fzf --prompt="Resource group: ")
  [[ -z "$rg" ]] && return 1
  resource=$(az resource list -g "$rg" --query '[].{name:name,type:type}' -o tsv | \
    fzf --prompt="Resource: " | awk '{print $1}')
  [[ -n "$resource" ]] && az resource show -g "$rg" -n "$resource" --resource-type \
    "$(az resource list -g "$rg" --query "[?name=='$resource'].type" -o tsv)"
}

# Print current Azure context
azwho() {
  echo "Account : $(az account show --query name -o tsv 2>/dev/null || echo 'not logged in')"
  echo "Sub ID  : $(az account show --query id -o tsv 2>/dev/null)"
  echo "Tenant  : $(az account show --query tenantId -o tsv 2>/dev/null)"
}

# ── Kubernetes ────────────────────────────────────────────────────────────────

# Switch k8s context interactively
kswitch() {
  local ctx
  ctx=$(kubectl config get-contexts -o name | fzf --prompt="Context: ")
  [[ -n "$ctx" ]] && kubectl config use-context "$ctx"
}

# Get all pods and their statuses with fzf
kpods() {
  local ns="${1:---all-namespaces}"
  kubectl get pods $ns -o wide | fzf --header-lines=1
}

# Tail logs from a pod picked with fzf
klogs() {
  local ns="${1:-default}"
  local pod
  pod=$(kubectl get pods -n "$ns" -o name | sed 's|pod/||' | fzf --prompt="Pod: ")
  [[ -n "$pod" ]] && kubectl logs -f -n "$ns" "$pod"
}

# Port-forward a service picked with fzf
kfwd() {
  local ns="${1:-default}" local_port="${2:-8080}"
  local svc
  svc=$(kubectl get svc -n "$ns" -o name | sed 's|service/||' | fzf --prompt="Service: ")
  local svc_port
  svc_port=$(kubectl get svc -n "$ns" "$svc" -o jsonpath='{.spec.ports[0].port}')
  [[ -n "$svc" ]] && kubectl port-forward -n "$ns" "svc/$svc" "${local_port}:${svc_port}"
}

# Watch pods in a namespace
kwatch() { watch -n 2 kubectl get pods -n "${1:-default}" -o wide; }

# ── Docker ────────────────────────────────────────────────────────────────────

# Exec into a container picked with fzf
dsh() {
  local container shell="${1:-/bin/sh}"
  container=$(docker ps --format '{{.Names}}' | fzf --prompt="Container: ")
  [[ -n "$container" ]] && docker exec -it "$container" "$shell"
}

# Remove all stopped containers and dangling images
dclean() {
  docker container prune -f
  docker image prune -f
  echo "Cleaned stopped containers and dangling images."
}

# ── Terraform ─────────────────────────────────────────────────────────────────

# Switch terraform workspace interactively
tfwswitch() {
  local ws
  ws=$(terraform workspace list | tr -d ' *' | fzf --prompt="Workspace: ")
  [[ -n "$ws" ]] && terraform workspace select "$ws"
}

# Init, plan, apply shortcut with confirmation
tfup() {
  terraform init && terraform plan -out=tfplan && \
    read -r "?Apply this plan? [y/N] " confirm && \
    [[ "$confirm" =~ ^[Yy]$ ]] && terraform apply tfplan
}

# ── Python / uv ───────────────────────────────────────────────────────────────

# Create a new uv project with a central venv (see uvenv)
pynew() {
  local name="${1:?Usage: pynew <project-name> [python-version]}"
  local pyver="${2:-3.12}"
  uv init "$name" && cd "$name" && uvenv "$pyver"
  echo "Project $name ready. Python: $(python --version)"
}

# Activate the nearest project venv (walks up for .venv or .uv/venv-path)
va() {
  if typeset -f _auto_activate_venv >/dev/null; then
    _auto_activate_venv
    if [[ -n "$VIRTUAL_ENV" ]]; then
      echo "Activated: $VIRTUAL_ENV"
      return 0
    fi
  fi
  echo "No .venv / .uv/venv-path found in current or parent directories."
  return 1
}

# Run a script in a temporary uv environment
uvx-run() {
  local pkg="${1:?Usage: uvx-run <package> [args...]}"
  shift
  uv tool run "$pkg" "$@"
}

# ── Databricks ────────────────────────────────────────────────────────────────

# Set Databricks profile interactively
dbrprofile() {
  local profile
  profile=$(databricks auth profiles 2>/dev/null | tail -n +2 | awk '{print $1}' | \
    fzf --prompt="Databricks profile: ")
  [[ -n "$profile" ]] && export DATABRICKS_CONFIG_PROFILE="$profile" && \
    echo "Active profile: $profile"
}

# ── SSH ───────────────────────────────────────────────────────────────────────

# Interactive SSH host picker from ~/.ssh/config
sshi() {
  local host
  host=$(grep -E "^Host " ~/.ssh/config 2>/dev/null | awk '{print $2}' | \
    grep -v '\*' | fzf --prompt="SSH host: ")
  [[ -n "$host" ]] && ssh "$host"
}

# Generate a new ed25519 SSH key
ssh-newkey() {
  local name="${1:?Usage: ssh-newkey <name> [comment]}"
  local comment="${2:-$name@$(hostname)}"
  ssh-keygen -t ed25519 -C "$comment" -f "$HOME/.ssh/$name"
  echo "Key created: ~/.ssh/$name"
  echo "Public key:"
  cat "$HOME/.ssh/$name.pub"
}

# ── Networking ────────────────────────────────────────────────────────────────

# Check if a host/port is reachable
check-port() {
  local host="${1:?Usage: check-port <host> <port>}" port="${2:?}"
  nc -zv "$host" "$port" 2>&1 && echo "OPEN" || echo "CLOSED"
}

# Show listening ports grouped
listening() {
  lsof -iTCP -sTCP:LISTEN -P -n | awk 'NR>1 {print $1, $9}' | sort -u | column -t
}

# ── Utility ───────────────────────────────────────────────────────────────────

# b64 / b64e / b64d are defined once, in the Base64 section further down.
# (They used to be defined twice; the stdin-aware versions are the real ones.)

# Pretty-print JSON from clipboard or pipe
jsonpp() {
  if [[ -t 0 ]]; then
    pbpaste | jq . | bat -l json
  else
    jq . | bat -l json
  fi
}

# Create a .env file from a template
envcp() {
  local src="${1:-.env.example}" dst="${2:-.env}"
  [[ -f "$dst" ]] && { echo "$dst already exists. Skipping."; return 1; }
  cp "$src" "$dst" && echo "Created $dst from $src"
}

# Quick HTTP server in current directory
httpserver() {
  local port="${1:-8080}"
  echo "Serving $(pwd) at http://localhost:${port}"
  python3 -m http.server "$port"
}

# Show disk usage sorted by size
dusort() { du -sh "${1:-.}"/* | sort -rh | head -20; }

# Calculator
calc() { python3 -c "import math; print($*)"; }

# Repeat a command N times
repeat-cmd() {
  local n="${1:?Usage: repeat-cmd <n> <command...>}"
  shift
  for ((i=1; i<=n; i++)); do
    echo "--- Run $i/$n ---"
    "$@"
  done
}

# Show the dotfiles help/summary
dothelp() {
  bat "$DOTFILES/README.md" 2>/dev/null || cat "$DOTFILES/README.md"
}

# Create/reuse a central uv venv (like conda envs) and link it into the project.
# Usage: uvenv [python-version] [env-name]
#   Real env:  $UV_VENV_HOME/<env-name>   (default ~/.venvs, outside OneDrive)
#   Project:   .venv → symlink (IDEs) + .uv/venv-path (shell/hook)
uvenv() {
  local home="${UV_VENV_HOME:-$HOME/.venvs}"
  local project_name py_version env_name target_dir

  project_name="$(basename "$PWD")"

  if [[ -n "${1:-}" ]]; then
    py_version="$1"
  elif [[ -f .python-version ]]; then
    py_version="$(<.python-version)"
    py_version="${py_version%%$'\n'}"
  else
    py_version="$(uv python find 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1 \
      || python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
  fi

  env_name="${2:-${project_name}-py${py_version}}"
  target_dir="$home/$env_name"

  mkdir -p "$home"

  if [[ ! -d "$target_dir" ]]; then
    echo "Creating venv: $env_name (Python $py_version)"
    uv venv "$target_dir" --python "$py_version" || return 1
  else
    echo "Reusing venv: $env_name"
  fi

  # Replace local .venv with symlink to central store (PyCharm/IntelliJ/VS Code)
  if [[ -e .venv || -L .venv ]]; then
    rm -rf .venv
  fi
  ln -sfn "$target_dir" .venv

  mkdir -p .uv
  printf '%s\n' "$target_dir" > .uv/venv-path

  # IDE hints. PyCharm/IntelliJ resolve the .venv symlink natively; Zed and
  # VS Code need to be told, and direnv covers every terminal-based editor.
  _uvenv_ide_hints "$target_dir"

  # Keep the symlink and cache out of git (and out of OneDrive sync).
  _uvenv_ignore

  # shellcheck disable=SC1091
  source "$target_dir/bin/activate"
  export UV_PYTHON="$target_dir/bin/python"
  export UV_PROJECT_ROOT="$PWD"

  echo "Activated"
  echo "  Env:    $env_name"
  echo "  Real:   $target_dir"
  echo "  Link:   $PWD/.venv"
  echo "  Python: $(command -v python) ($(python --version 2>&1))"
}

# Write per-IDE interpreter hints so an editor opened on this project resolves
# the central venv without manual configuration.
_uvenv_ide_hints() {
  local target="$1"

  if [[ ! -f .envrc ]]; then
    printf '%s\n' 'source .venv/bin/activate' 'unset PS1' > .envrc
    command -v direnv &>/dev/null && direnv allow . &>/dev/null
  fi

  if [[ -d .vscode || -n "${UVENV_WRITE_IDE:-}" ]]; then
    mkdir -p .vscode
    [[ -f .vscode/settings.json ]] || printf '{\n  "python.defaultInterpreterPath": "%s/bin/python"\n}\n' \
      "$target" > .vscode/settings.json
  fi

  if [[ -d .zed || -n "${UVENV_WRITE_IDE:-}" ]]; then
    mkdir -p .zed
    [[ -f .zed/settings.json ]] || cat > .zed/settings.json <<ZEDEOF
{
  "lsp": {
    "pyright": {
      "settings": {
        "python": {
          "pythonPath": "$target/bin/python",
          "venvPath": "${target:h}",
          "venv": "${target:t}"
        }
      }
    }
  }
}
ZEDEOF
  fi
}

# Ensure the venv symlink, uv cache and IDE hint files are never committed
# and never sync to OneDrive.
_uvenv_ignore() {
  local gi=".gitignore" entry
  for entry in '.venv' '.uv/' '__pycache__/' '.envrc'; do
    [[ -f "$gi" ]] && grep -qxF "$entry" "$gi" && continue
    printf '%s\n' "$entry" >> "$gi"
  done
}

# Report projects whose .venv is a real directory rather than a symlink — those
# are being synced to the cloud and will corrupt.
uvdoctor() {
  local root="${1:-$PWD}" found=0
  print "Scanning $root for venvs stored in-tree (OneDrive-unsafe)…"
  while IFS= read -r d; do
    if [[ -d "$d" && ! -L "$d" ]]; then
      print "  UNSAFE  ${d:h}  (.venv is a real directory — run: cd ${d:h} && uvenv)"
      found=1
    fi
  done < <(find "$root" -maxdepth 4 -name .venv -not -path '*/.git/*' 2>/dev/null)
  (( found )) || print "  All clear — every .venv is a symlink into ${UV_VENV_HOME:-$HOME/.venvs}"
}

# Run a terraform command with debug logging, without polluting every other run.
tfdebug() {
  TF_LOG="${TF_LOG_LEVEL:-DEBUG}" TF_LOG_PATH="${TF_LOG_PATH:-$PWD/terraform-debug.log}" \
    terraform "$@"
  print "terraform debug log: ${TF_LOG_PATH:-$PWD/terraform-debug.log}"
}

# Activate a named central venv: workon lion-py3.12
workon() {
  local home="${UV_VENV_HOME:-$HOME/.venvs}"
  local name="${1:?Usage: workon <env-name>}"
  local target="$home/$name"
  [[ -f "$target/bin/activate" ]] || { echo "No venv: $target"; return 1; }
  # shellcheck disable=SC1091
  source "$target/bin/activate"
  export UV_PYTHON="$target/bin/python"
  echo "Activated: $target"
}

# List central venvs
lsvenv() {
  local home="${UV_VENV_HOME:-$HOME/.venvs}"
  [[ -d "$home" ]] || { echo "No venvs in $home"; return 0; }
  ls -1 "$home"
}

uvinfo() {
  echo "Python:    $(command -v python 2>/dev/null || echo none)"
  echo "Version:   $(python --version 2>&1 || true)"
  echo "VIRTUAL_ENV: ${VIRTUAL_ENV:-}"
  echo "UV_PYTHON:   ${UV_PYTHON:-}"
  echo "UV_PROJECT_ROOT: ${UV_PROJECT_ROOT:-}"
  echo "UV_VENV_HOME: ${UV_VENV_HOME:-$HOME/.venvs}"
  if [[ -L .venv ]]; then
    echo ".venv link: $(readlink .venv)"
  elif [[ -d .venv ]]; then
    echo ".venv: local directory (not a symlink)"
  fi
}

# Base64 Encode and Decode functions
b64() {
  if [[ "$1" == "encode" ]]; then
    # Encode input string
    echo -n "$2" | base64
  elif [[ "$1" == "decode" ]]; then
    # Decode input string
    echo "$2" | base64 --decode
  else
    echo "Usage: b64 encode <string> | b64 decode <base64_string>"
  fi
}

# Base64 Encoding
b64e() {
  if [[ -t 0 ]]; then
    # If input is provided as an argument
    echo -n "$1" | base64
  else
    # If input is piped in
    base64
  fi
}

# Base64 Decoding 
b64d() {
  if [[ -t 0 ]]; then
    # If input is provided as an argument
    echo "$1" | base64 --decode
  else
    # If input is piped in
    base64 --decode
  fi
}

# Taskwarrior
# ---- Filter by Tag ----
tasktag() {
  if [[ -z "$1" ]]; then
    echo "Usage: ttag <tag>"
    return 1
  fi
  task +$1 list
}

# ---- Filter by Project ----
taskpro() {
  if [[ -z "$1" ]]; then
    echo "Usage: tproj <project>"
    return 1
  fi
  task project:$1 list
}

# ---- Task Summary ----
tasks() {
  echo "📊 Summary by Project:"
  task summary
  echo
  echo "📈 Overview by Tags:"
  task tags
}


# ---- Completed Tasks ----
taskdone() {
  local limit=${1:-10}
  echo "✅ Recently Completed Tasks (limit:$limit)"
  task completed limit:$limit
}

# ---- Tasks Due Today/Tomorrow ----
taskdue() {
  echo "📅 Tasks Due Today:"
  task due:today list
  echo
  echo "🕒 Tasks Due Tomorrow:"
  task due:tomorrow list
}

# ---- Shorthand for adding tasks with project + priority ----
taph() {
  # Usage: taph <project> <description>
  # Example: taph mvis "Finish movie visualization"
  task add project:"$1" priority:H "${@:2}"
}

tapm() {
  # Usage: tapm <project> <description>
  # Adds with medium priority
  task add project:"$1" priority:M "${@:2}"
}

tapl() {
  # Usage: tapl <project> <description>
  # Adds with low priority
  task add project:"$1" priority:L "${@:2}"
}

# ---- Beautiful Today View ----
tt() {
  local today_count=$(task due.after:today-1d or due:today or due.before:today+1d status:pending count 2>/dev/null || echo "0")
  local overdue_count=$(task +OVERDUE status:pending count 2>/dev/null || echo "0")
  local active_count=$(task +ACTIVE status:pending count 2>/dev/null || echo "0")

  # Header with date
  echo ""
  echo "╔════════════════════════════════════════════════════════════════╗"
  echo "║  📅 TODAY'S TASKS - $(date '+%A, %B %d, %Y')"
  echo "╚════════════════════════════════════════════════════════════════╝"
  echo ""

  # Statistics
  echo "📊 Quick Stats:"
  echo "   • Today's tasks: $today_count"
  echo "   • Overdue: $overdue_count"
  echo "   • Active: $active_count"
  echo ""

  # Overdue tasks (if any)
  if [ "$overdue_count" -gt 0 ]; then
    echo "🔴 OVERDUE TASKS:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    task +OVERDUE status:pending today
    echo ""
  fi

  # Today's tasks
  if [ "$today_count" -gt 0 ]; then
    echo "📋 TODAY'S TASKS:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    task due.after:today-1d or due:today or due.before:today+1d status:pending today
    echo ""
  else
    echo "✨ No tasks due today!!"
    echo ""
  fi

  # Active tasks
  if [ "$active_count" -gt 0 ]; then
    echo "▶️  ACTIVE TASKS:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    task +ACTIVE status:pending
    echo ""
  fi

  # Footer
  echo "💡 Quick commands:"
  echo "   • ta \"task\" - Add new task"
  echo "   • td <id>    - Mark task as done"
  echo "   • tst <id>   - Start a task"
  echo "   • tn         - View next actions"
  echo ""
}

# ---- Backup Tasks ----
tbackup() {
  local backup_file="$HOME/.task/backup_$(date +%Y%m%d_%H%M%S).tar.gz"
  mkdir -p "$HOME/.task"
  tar -czf "$backup_file" -C "$HOME" .task
  echo "✅ Backup created: $backup_file"
}
