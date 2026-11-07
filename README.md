# dotfiles

One configuration for every Mac — personal or Jamf-managed work laptop. The
machines differ only in a small, uncommitted `~/.config/dotfiles/machine.env`:

```bash
DOTFILES_BUNDLES="core tui azure k8s iac data"   # + docs gui (brew/extra/)
DOTFILES_RUNTIME=rancher                     # docker | rancher
DOTFILES_AI=cursor                           # claude | cursor | both
DOTFILES_IDENTITY=work                       # default git identity
CORP_CA_BUNDLE=                              # corporate root CA, if TLS is inspected
```

The first `./install.sh` creates it from auto-detection (Jamf/MDM → rancher,
cursor, work; otherwise docker, claude, personal). Edit it and re-run to change.

## Quick start

On a fresh Mac, `git` comes with the Xcode Command Line Tools:

```bash
xcode-select --install   # GUI dialog; wait for it to finish
git clone https://github.com/aakara-dev/mydotfiles.git ~/.mydotfiles && cd ~/.mydotfiles
./install.sh --check     # dry run: machine.env, missing packages, planned links
./install.sh             # bootstrap + link (idempotent)
./install.sh doctor      # verify
exec zsh
```

HTTPS clone works behind proxies that block SSH. Existing files are backed up as
`*.bak.<timestamp>`, never overwritten. Later, on any machine: `./install.sh update`
(fast-forward pull, then bootstrap and link).

## Jamf-managed Macs

The installer detects Jamf/MDM and adapts. Nothing extra to configure:

| Problem on a managed Mac | What the installer does |
|---|---|
| TLS-inspecting proxy (Zscaler, Netskope): `brew`, `uv`, `az`, `pip` fail with certificate errors | Builds `~/.config/dotfiles/ca-bundle.pem` from the macOS keychains (public roots plus the MDM-installed proxy root) on every bootstrap, and points `SSL_CERT_FILE`, `REQUESTS_CA_BUNDLE`, `CURL_CA_BUNDLE`, `NODE_EXTRA_CA_CERTS` and `GIT_SSL_CAINFO` at it. Rebuild by hand: `./install.sh ca` |
| Just-in-time admin | Elevate first, then run `./install.sh`: Homebrew and app casks need admin; everything else runs as you. Not elevated? App casks go to `~/Applications`, and if Homebrew is missing the installer stops and tells you to elevate or use Self Service |
| IT blocks a package | Add its Homebrew/uv name to `DOTFILES_SKIP` in `~/.config/dotfiles/machine.env` (e.g. `DOTFILES_SKIP="ghostty raycast"`). Bootstrap, `--check`, `doctor` and cleanup ignore it on that machine only; the shared Brewfiles stay the same. One failing package never stops the rest, and bootstrap names the bundle that failed |
| IT already installed Rancher Desktop / Cursor / Docker | Casks skip themselves when the `.app` exists in either Applications folder |
| Jamf configuration profiles | `./install.sh macos` is never run automatically |
| SSH to GitHub blocked | `~/.gitconfig-work` rewrites `git@github.com:` to HTTPS |

## Keeping Homebrew in sync

| Situation | Do this |
|---|---|
| Machine already has Homebrew and years of packages; want a clean setup | `./install.sh fresh --check` (preview), then `./install.sh fresh`: backs up to `~/.config/dotfiles/backups/Brewfile.<ts>`, asks for `yes`, removes every formula/cask/tap and uv tool the bundles don't list, then installs. Restore: `brew bundle --file=<backup>`. Elevate (JIT) first so apps in `/Applications` can be removed |
| Want to keep some of those | `./install.sh drift --adopt` writes them to `Brewfile.local` (this machine only). Delete lines you don't want, move shared ones into a `brew/*.Brewfile`, then run `fresh` |
| Installing something new | `bi <pkg>` installs and records it in `Brewfile.local`; `bi -b k8s <pkg>` records it in `brew/k8s.Brewfile` for every machine (commit it) |
| Ran a bare `brew install` anyway | `doctor` warns; `./install.sh drift` (or `brewdrift`) lists what's unrecorded |
| Upgrading | `brewup` (no `--greedy`): apps that update themselves (Raycast, Docker, Cursor…) are left to their own updater |
| `It seems there is already an App at …` on upgrade | `brewfix <cask>`: adopts the existing `.app`, else reinstalls over it; settings in `~/Library` are kept |

Casks always install to the machine's `DOTFILES_APPDIR` (managed default
`~/Applications`, so upgrades need no admin), for both `bootstrap` and interactive
`brew upgrade`. A cask whose app exists but that brew didn't install (IT put it
there) is skipped, never removed.

Check a machine with `./install.sh doctor`: the **Machine** section shows whether
it's managed, admin status, the CA bundle, and whether HTTPS to Homebrew works.

## Layout

| Path | What |
|---|---|
| `install.sh`, `scripts/` | installer, `bootstrap.sh` (packages), `link.sh` (stow), `doctor.sh`, `mcp-install.sh`, `macos.sh` (opt-in) |
| `brew/*.Brewfile` | capability bundles: `core`, `tui`, `azure`, `k8s`, `iac`, `runtime-{docker,rancher}`, `ai-{claude,cursor}` |
| `brew/extra/` | `data` (in the default set), opt-in `docs`, `gui` |
| `home/` | stowed into `$HOME`: `.zshrc`, `.config/zsh/`, git, starship, ghostty |
| `agents/AGENTS.md` | the one global instruction file for both AI tools |
| `agents/skills/` | skills shared by Claude Code and Cursor |
| `agents/lib/` | hook logic (guards, headers) + tests |
| `agents/claude/`, `agents/cursor/` | tool-specific settings, hooks, rules |

Per-machine extras go in `Brewfile.local` (gitignored); secrets and one-off env
in `~/.zshrc.local` (never committed, loaded last).

## Toolset

- **core** — ghostty, git, gh, glab, uv, ripgrep, fd, bat, eza, fzf, zoxide, jq, yq, delta, difftastic, starship, direnv, neovim, pre-commit, gitleaks, shellcheck, shfmt
- **tui** — zellij, yazi, atuin, bottom, dust, procs, jless, xh, serpl, ast-grep, hyperfine, tokei (Rust) · lazygit, lazydocker (Go)
- **azure** — az, azd, kubelogin (Azure's, for AKS Entra ID), azcopy. `aksget <rg> <cluster>` fetches AKS creds and converts them for Entra ID
- **k8s** — kubectl, kubectx/kubens, helm, stern, kubeconform, kubecolor, k9s, kubeseal
- **iac** — terraform (hashicorp/tap; no terragrunt/terramate), terraform-docs, hadolint, trivy, dive
- **data** (default) — databricks CLI, duckdb, psql, openjdk@17, Oracle SQLcl, csvlens, visidata; dbt / sqlfluff / sqllineage / harlequin via `uv tool`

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
