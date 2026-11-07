# core.Brewfile — every machine. Shell, search, git, quality gates, Python.

# Skip an app IT installed outside brew (it exists, but brew has no Caskroom
# entry for it). Apps brew manages stay listed, so cleanup never removes them.
it_owned = ->(app, token) { ["/Applications", "#{Dir.home}/Applications"].any? { |d| File.exist?("#{d}/#{app}.app") } && !File.exist?("#{ENV.fetch("HOMEBREW_PREFIX", "/opt/homebrew")}/Caskroom/#{token}") }

# ── Shell ─────────────────────────────────────────────────────────────────────
brew "stow"                       # drives scripts/link.sh
brew "starship"
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "zsh-completions"
brew "direnv"
brew "fzf"
brew "zoxide"
cask "font-meslo-lg-nerd-font"
cask "ghostty" unless it_owned.("Ghostty", "ghostty")   # terminal; config in home/.config/ghostty

# ── Find / view / edit ────────────────────────────────────────────────────────
brew "ripgrep"
brew "fd"
brew "bat"
brew "eza"
brew "sd"
brew "jq"
brew "yq"
brew "tlrc"                       # tldr pages
brew "neovim"

# ── Git ───────────────────────────────────────────────────────────────────────
brew "git"
brew "git-delta"
brew "difftastic"
brew "gh"
brew "glab"                       # GitLab CLI (MRs, CI lint)

# ── Quality gates (pre-commit in this repo and most others) ───────────────────
brew "pre-commit"
brew "gitleaks"
brew "shellcheck"
brew "shfmt"

# ── Python ────────────────────────────────────────────────────────────────────
brew "uv"                         # the only Python toolchain; CLIs via uv-tools.txt
