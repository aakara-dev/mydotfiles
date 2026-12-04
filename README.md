# dotfiles

macOS dotfiles plus one agent pack shared by Claude Code and Cursor. The same
repo goes on every machine; nothing in it is machine-specific. Per-laptop
extras — casks, aliases, credentials, default git identity — live in untracked
`~/.*.local` files.

---

## Quick start

### A brand-new laptop

```bash
xcode-select --install                       # wait for it to finish
git clone <your-remote> ~/.mydotfiles        # any path works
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
├── tools/                repo-owned CLIs, linked into ~/.local/bin (filetree)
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
