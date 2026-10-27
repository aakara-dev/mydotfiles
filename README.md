# dotfiles

One configuration for every Mac — personal or Jamf-managed work laptop. The
machines differ only in a small, uncommitted `~/.config/dotfiles/machine.env`:

```bash
DOTFILES_BUNDLES="core tui azure k8s iac"   # + data docs gui (brew/extra/)
DOTFILES_RUNTIME=rancher                     # docker | rancher
DOTFILES_AI=cursor                           # claude | cursor | both
DOTFILES_IDENTITY=work                       # default git identity
CORP_CA_BUNDLE=                              # corporate root CA, if TLS is inspected
```

The first `./install.sh` creates it from auto-detection (Jamf/MDM → rancher,
cursor, work; otherwise docker, claude, personal). Edit it and re-run to change.

## Quick start

```bash
git clone git@github.com:aakara-dev/mydotfiles.git ~/.mydotfiles && cd ~/.mydotfiles
./install.sh --check     # dry run: machine.env, missing packages, planned links
./install.sh             # bootstrap + link (idempotent)
./install.sh doctor      # verify
exec zsh
```

Existing files are backed up as `*.bak.<timestamp>`, never overwritten.
Links from the previous `shared/ personal/ work/` layout are migrated automatically.

## Layout

| Path | What |
|---|---|
| `install.sh`, `scripts/` | installer, `bootstrap.sh` (packages), `link.sh` (stow), `doctor.sh`, `mcp-install.sh`, `macos.sh` (opt-in) |
| `brew/*.Brewfile` | capability bundles: `core`, `tui`, `azure`, `k8s`, `iac`, `runtime-{docker,rancher}`, `ai-{claude,cursor}` |
| `brew/extra/` | opt-in bundles: `data`, `docs`, `gui` |
| `home/` | stowed into `$HOME`: `.zshrc`, `.config/zsh/`, git, starship, ghostty |
| `agents/AGENTS.md` | the one global instruction file for both AI tools |
| `agents/skills/` | skills shared by Claude Code and Cursor |
| `agents/lib/` | hook logic (guards, headers) + tests |
| `agents/claude/`, `agents/cursor/` | tool-specific settings, hooks, rules |

Per-machine extras go in `Brewfile.local` (gitignored); secrets and one-off env
in `~/.zshrc.local` (never committed, loaded last).

## Toolset

- **core** — git, gh, glab, uv, ripgrep, fd, bat, eza, fzf, zoxide, jq, yq, delta, difftastic, starship, direnv, neovim, pre-commit, gitleaks, shellcheck, shfmt
- **tui** — zellij, yazi, atuin, bottom, dust, procs, jless, xh, serpl, ast-grep, hyperfine, tokei, taskwarrior-tui (Rust) · lazygit, lazydocker, k9s (Go)
- **azure** — az, azd, kubelogin (Azure's, for AKS Entra ID)
- **k8s** — kubectl, kubectx/kubens, helm, stern, kubeconform, kubecolor
- **iac** — tenv (Terraform version per repo), terraform-docs, hadolint, trivy, dive

App casks (Docker/Rancher Desktop, Cursor, GUI apps) skip themselves when the
`.app` already exists, so Jamf-installed apps are left alone.

## Shell

No framework. Brew-installed autosuggestions + syntax highlighting, cached
`compinit`, and completions that Homebrew ships or that are generated once into
`~/.cache/zsh/completions` and refreshed only when the binary changes. Every
`conf.d/*.zsh` module guards itself on the tool it needs, so the same tree works
on both machines. Run `doctor` to see startup time (budget 200 ms).

## Docs

- [docs/agents.md](docs/agents.md) — Claude Code / Cursor setup, guardrails, token budget
- [docs/python-venvs.md](docs/python-venvs.md) — central uv venvs outside OneDrive
- [docs/secrets.md](docs/secrets.md) — where credentials live
