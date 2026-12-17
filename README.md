# rdots

macOS dotfiles plus one agent pack shared by Claude Code and Cursor, driven by
`rdots`, a small CLI installed from Homebrew. The same
repo goes on every machine; nothing in it is machine-specific. Per-laptop
extras — casks, aliases, credentials, default git identity — live in untracked
`~/.*.local` files.

---

## Quick start

### A brand-new laptop

```bash
# Homebrew first, if missing: https://brew.sh (it also installs the Xcode CLI tools)
brew install aakara-dev/tap/rdots
rdots init                       # asks where: Install dotfiles into [~/.mydotfiles]:
rdots install                    # bootstrap → link → macos
```

`rdots init` clones the repo into the folder you pick, records it in
`~/.dotfiles-path` and runs the read-only `--check`. It never installs on its own.

Without Homebrew yet, the same thing by hand:

```bash
xcode-select --install                       # wait for it to finish
git clone https://github.com/aakara-dev/rdots.git ~/.mydotfiles   # any path works
cd ~/.mydotfiles
./install.sh                                 # bootstrap → link → macos
```

Then make it this machine:

```bash
$EDITOR ~/.gitconfig.local       # uncomment the default identity
$EDITOR ~/.zshrc.local           # credentials, aliases (see examples/)
cp examples/Brewfile.work.example ~/.Brewfile.local   # optional, then edit
./install.sh bootstrap           # picks up ~/.Brewfile.local
./install.sh mcp                 # Claude Code MCP servers, if installed
./install.sh doctor
exec zsh
```

### A laptop already in use

Staged so nothing is destroyed: real files are backed up to
`<file>.bak.<timestamp>`, stale or broken symlinks are removed.

```bash
./install.sh --check             # 1. see exactly what would change
bash scripts/link.sh --adopt     # 2. optional: pull your current files into the repo
git diff                         #    review, `git checkout .` to prefer the repo
./install.sh link                # 3. link
./install.sh bootstrap           # 4. packages
./install.sh doctor
```

---

## Layout

```
.
├── install.sh            entrypoint — --check, or a single step
├── Brewfile              packages for every machine
├── packages/             uv-tools.txt (Python CLIs), npm-tools.txt
├── home/                 stowed into $HOME
│   ├── zsh/              .zshrc + .config/zsh/{path,exports,aliases,functions}
│   │   └── …/modules/    one file per tool — AUTO-DISCOVERED
│   ├── git/              .gitconfig + identity includes
│   └── config/           starship, ghostty, other ~/.config payloads
├── agents/               ONE pack for Claude Code and Cursor
│   ├── AGENTS.md         global instructions
│   ├── skills/           18 skills (language rules load by file type)
│   ├── subagents/        sql-reviewer, k8s-debugger, pipeline-reviewer
│   ├── hooks/            guard-shell, guard-read, guard-prompt (both hosts)
│   ├── lib/              guards.py (patterns), hookio.py (host protocol)
│   ├── claude/           settings.json, statusline.sh
│   ├── cursor/           hooks.json, cli-config.json.example
│   ├── templates/        AGENTS.md / .cursorignore for new repos
│   └── mcp-servers.json  MCP manifest (scripts/mcp-install.sh)
├── tools/                repo-owned CLIs: rdots (Rust, via brew), filetree (~/.local/bin)
├── examples/             per-machine starting points for the ~/.*.local files
├── scripts/              bootstrap link macos doctor mcp-install new-module new-skill uninstall
└── tests/                guard + hook protocol tests
```

## Machine-local files (never committed)

| File | Holds | Seeded by |
|------|-------|-----------|
| `~/.zshrc.local` | credentials, machine aliases, PATH tweaks — sourced last | `link.sh` |
| `~/.Brewfile.local` | casks/formulae for this machine only | you (`examples/Brewfile.*`) |
| `~/.gitconfig.local` | default git identity for this machine | `link.sh` |
| `~/.gitconfig-work.local` | work name/email for repos under `~/onedrive/`, `~/workspace/` | `link.sh` (template) |

Git identity is still directory-driven: `includeIf` in `.gitconfig` picks work
for `~/onedrive/` and `~/workspace/`, personal for `~/dev/`, on any machine.
`user.useConfigOnly` makes git refuse to commit rather than guess.

---

## Everyday commands

| Command | What it does |
|---------|--------------|
| `./install.sh doctor` | health check — links, agents, tools, brew drift, shell startup |
| `./install.sh --check` | dry run; changes nothing |
| `reload` | restart the shell with new config |
| `scripts/new-module.sh <tool>` | scaffold a shell module |
| `scripts/new-skill.sh <name>` | scaffold an agent skill |
| `uvenv` / `workon <TAB>` | create or activate a central venv |
| `uvdoctor` | find projects whose `.venv` is a real dir (OneDrive-unsafe) |

`rdots <step>` runs the same steps from any directory: `rdots doctor`,
`rdots check`, `rdots link`, `rdots bootstrap`, `rdots mcp`, plus `rdots status`
(git status + quiet doctor), `rdots update` (`git pull --ff-only`, then relink),
`rdots edit [file]` and `cd "$(rdots path)"`.

## Customise with rdots

Each `add` edits the file the dotfiles already use, skips duplicates, and shows
the diff. Packages are installed straight away unless you pass `--no-install`.
Nothing is committed until `rdots save`.

| Command | Goes into |
|---------|-----------|
| `rdots add brew jq -m "JSON CLI"` | `Brewfile`, `# ── Added by rdots` section |
| `rdots add cask slack --local` | `~/.Brewfile.local` (this machine only) |
| `rdots add tap user/repo` | `Brewfile`, next to the other taps |
| `rdots add uv sqlfluff` / `rdots add npm @scope/cli` | `packages/uv-tools.txt` / `npm-tools.txt` |
| `rdots add alias gs 'git status -sb'` | `aliases.zsh`; `--module git` or `--local` for `~/.zshrc.local` |
| `rdots add function mkzip` | stub in `functions.zsh`, opened in `$EDITOR` |
| `rdots add module <tool>` / `rdots add skill <name>` | `scripts/new-module.sh` / `new-skill.sh` |
| `rdots add link ~/.config/tool/config.toml` | moved to `home/config/…`, symlinked back |
| `rdots list brews\|aliases\|functions\|modules\|links\|plugins` | read-only inventory |
| `rdots save -m "feat: add jq"` | `git add -A && git commit` (never pushes) |

`add link` refuses folders (stow links files, not directories) and anything that
looks like a secret (`.env*`, keys, `*credential*`, `*.local`).

**Plugins.** `rdots foo args…` runs `scripts/rdots-foo.sh args…` with `$DOTFILES`
set, and `rdots --help` lists them with the script's first comment line. New
behaviour can ship as a bash script in this repo; the Rust code in `tools/rdots/`
only changes for core features.

**Releasing rdots.** Bump `version` in `tools/rdots/Cargo.toml`, then
`git tag vX.Y.Z && git push origin vX.Y.Z`. `.github/workflows/release.yml`
builds four targets and publishes; copy the `.sha256` values into
`Formula/rdots.rb` in `aakara-dev/homebrew-tap`.

---

## How it fits together

**Linking.** `home/` is stowed with `--no-folding`, so `~/.config` stays a real
directory and only leaf files are symlinks. `agents/` is linked explicitly: the
same source goes into `~/.claude` and `~/.cursor`, each **only if that agent is
installed** (CLI on PATH, app present, or its config dir exists). Links an older
layout left dangling into this repo are pruned on every link; nothing else is.

**Agents.** One instruction file, one set of skills, one set of hooks. Cursor
ignores the Claude-only skill keys (`paths:`, `allowed-tools:`), and each hook
detects which host called it. See [docs/agents.md](docs/agents.md).

**Python.** Real venvs live in `~/.venvs/<project>-py<X.Y>`; projects hold only a
`.venv` symlink, because a real `.venv` under OneDrive corrupts on sync. See
[docs/python-venvs.md](docs/python-venvs.md).

**Secrets.** Not in the repo, plaintext or encrypted. Export them in
`~/.zshrc.local`. gitleaks, `detect-private-key` and a `.env` blocker run in
pre-commit as backstops. See [docs/secrets.md](docs/secrets.md).

**Quality.** `pre-commit` runs gitleaks, shellcheck, shfmt, ruff and the guard
tests; CI runs the same plus `install.sh --check` on macOS.

---

## Docs

- [docs/agents.md](docs/agents.md) — the agent pack, hooks, and how each host consumes it
- [docs/adding-a-tool.md](docs/adding-a-tool.md) — modules, packages, skills, safety rules, MCP
- [docs/python-venvs.md](docs/python-venvs.md) — the central venv model and IDE setup
- [docs/secrets.md](docs/secrets.md) — where credentials live and how MCP servers pick them up
