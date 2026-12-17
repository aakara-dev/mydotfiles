# Brewfile — installed on EVERY machine. Machine-only extras go in ~/.Brewfile.local.
# Applied by scripts/bootstrap.sh, followed by ~/.Brewfile.local (never committed;
# starting points in examples/Brewfile.*.example).

tap "hashicorp/tap"
tap "xo/xo"

# ── Shell & prompt ────────────────────────────────────────────────────────────
brew "starship"                 # Cross-shell prompt
brew "zsh-completions"
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "stow"                     # Symlink manager — drives scripts/link.sh
brew "direnv"                   # Per-directory env; also picks up uv venvs
brew "atuin"                    # Encrypted shell-history sync BETWEEN your laptops
brew "tmux"
brew "sesh"                     # tmux session manager with fzf picker

# ── Core CLI ──────────────────────────────────────────────────────────────────
brew "bat"                      # cat with syntax highlighting
brew "eza"                      # modern ls
brew "fd"                       # modern find
brew "fzf"                      # fuzzy finder
brew "ripgrep"                  # fast grep
brew "sd"                       # sane sed replacement
brew "jq"                       # JSON processor
brew "yq"                       # YAML processor
brew "jless"                    # JSON viewer TUI — for large API/ARM payloads
brew "zoxide"                   # smarter cd
brew "tlrc"                     # tldr client
brew "tree"
brew "watch"
brew "watchexec"                # run a command when files change
brew "entr"                     # simpler file-watch runner
brew "wget"
brew "curl"
brew "hyperfine"                # benchmark shell commands
brew "tokei"                    # count lines of code by language
brew "dust"                     # du replacement, sorted by size
brew "procs"                    # ps replacement
brew "btop"                     # process/resource monitor
brew "bottom"                   # alternative monitor (btm)
brew "htop"

# ── Files & navigation ────────────────────────────────────────────────────────
brew "yazi"                     # terminal file manager
brew "ffmpegthumbnailer"        # yazi previews
brew "sevenzip"                 # yazi archive previews
brew "poppler"                  # yazi PDF previews
brew "imagemagick"
brew "superfile"

# ── Git & VCS ─────────────────────────────────────────────────────────────────
brew "git"
brew "git-delta"                # better diffs
brew "git-lfs"
brew "lazygit"                  # git TUI
brew "difftastic"               # syntax-aware diff
brew "gh"                       # GitHub CLI — personal work lives on GitHub
brew "pre-commit"

# ── Security & secrets ────────────────────────────────────────────────────────
brew "gnupg"
brew "gitleaks"                 # secret scanning (pre-commit hook)
brew "trufflehog"               # deeper secret scanning for history audits

# ── Python ────────────────────────────────────────────────────────────────────
brew "uv"                       # the only Python package manager used here
# Python CLIs (dbt, sqlfluff, harlequin, ...) come from packages/uv-tools.txt

# ── Data ──────────────────────────────────────────────────────────────────────
brew "duckdb"                   # query parquet/csv locally, fast
brew "sqlite"
brew "libpq"                    # psql, pg_dump without the full server
brew "pgcli"                    # postgres REPL with completion
brew "usql"                     # one CLI for postgres/oracle/databricks/duckdb
brew "visidata"                 # tabular data TUI — excellent for Databricks exports
brew "csvlens"                  # fast CSV viewer
brew "qsv"                      # CSV toolkit
brew "lazysql"                  # database TUI
brew "graphviz"                 # renders SQL lineage graphs

# ── Docs ──────────────────────────────────────────────────────────────────────
brew "pandoc"                   # markdown → pdf/docx/confluence-html
brew "terraform-docs"           # auto-generated Terraform module READMEs
brew "helm-docs"                # auto-generated Helm chart READMEs
brew "glow"                     # markdown in the terminal
brew "slides"                   # terminal presentations
cask "quarto"                   # notebooks → reports/dashboards

# ── Containers & IaC (client tooling; the runtime goes in ~/.Brewfile.local) ──
brew "hashicorp/tap/terraform"
# tflint pulled from homebrew-core and its own tap is gone too — install from
# GitHub releases if needed: https://github.com/terraform-linters/tflint
brew "hadolint"                 # Dockerfile linter
brew "trivy"                    # vulnerability scanner
brew "dive"                     # inspect docker image layers
brew "lazydocker"               # container TUI

# ── Kubernetes ────────────────────────────────────────────────────────────────
brew "kubectl"
brew "kubectx"                  # context/namespace switching
brew "kubecolor"                # colourised kubectl output
brew "k9s"                      # cluster TUI
brew "helm"
brew "kustomize"
brew "stern"                    # multi-pod log tailing
brew "krew"                     # kubectl plugin manager

# ── Networking ────────────────────────────────────────────────────────────────
brew "openssh"
brew "nmap"
brew "httpie"
brew "grpcurl"

# ── Editors ───────────────────────────────────────────────────────────────────
brew "neovim"

# ── Shell scripting quality ───────────────────────────────────────────────────
brew "shellcheck"               # required by pre-commit
brew "shfmt"

# ── Build toolchain ───────────────────────────────────────────────────────────
brew "make"
brew "cmake"
brew "gcc"
brew "go"
brew "node"
brew "pnpm"
brew "yarn"

# ── Task tracking ─────────────────────────────────────────────────────────────
brew "task"                     # Taskwarrior — drives the Übersicht widget

# ── Casks: terminal & desktop ─────────────────────────────────────────────────
cask "ghostty"
cask "raycast"
cask "google-chrome"
cask "zed"
cask "sublime-text"
cask "rectangle"
cask "stats"

# ── Fonts (Nerd Fonts for Starship/Neovim glyphs) ─────────────────────────────
cask "font-meslo-lg-nerd-font"

# ── Added by rdots ────────────────────────────────────────────────────────────
brew "aakara-dev/tap/rdots"     # this repo's CLI
